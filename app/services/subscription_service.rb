class SubscriptionService
  attr_reader :tenant

  def initialize(tenant)
    @tenant = tenant
  end

  # Create a new subscription for the tenant
  def create_subscription(plan:, user:, trial_ends_at: nil)
    return error_result('Plan not found or inactive') unless plan&.active?

    # Cancel existing active subscriptions
    tenant.subscriptions.where(status: 'active').find_each do |sub|
      sub.update(status: 'canceled', canceled_at: Time.current)
    end

    # Determine initial status
    status = trial_ends_at.present? ? 'trial' : 'active'

    # Create new subscription
    subscription = tenant.subscriptions.build(
      plan: plan,
      user: user,
      status: status,
      current_period_start: Time.current,
      current_period_end: calculate_period_end(plan.billing_interval),
      trial_ends_at: trial_ends_at
    )

    if subscription.save
      success_result(subscription: subscription)
    else
      error_result(subscription.errors.full_messages.join(', '))
    end
  end

  # Upgrade subscription to a higher-priced plan with proration
  def upgrade_subscription(subscription, new_plan, immediate: true)
    return error_result('Plan not found or inactive') unless new_plan&.active?
    return error_result('Subscription must be active or trial') unless %w[active trial].include?(subscription.status)

    # Calculate proration
    proration = calculate_proration(subscription, new_plan)

    # Update subscription
    subscription.plan = new_plan
    subscription.current_period_end = calculate_period_end(new_plan.billing_interval) if immediate

    if subscription.save
      success_result(subscription: subscription, proration_amount: proration)
    else
      error_result(subscription.errors.full_messages.join(', '))
    end
  end

  # Downgrade subscription to a lower-priced plan
  def downgrade_subscription(subscription, new_plan, immediate: false)
    return error_result('Plan not found or inactive') unless new_plan&.active?

    if immediate
      subscription.plan = new_plan
      if subscription.save
        success_result(subscription: subscription)
      else
        error_result(subscription.errors.full_messages.join(', '))
      end
    else
      # Schedule the downgrade for end of current period
      metadata = subscription.metadata || {}
      metadata['scheduled_plan_id'] = new_plan.id
      subscription.metadata = metadata
      
      if subscription.save
        success_result(subscription: subscription, scheduled: true)
      else
        error_result(subscription.errors.full_messages.join(', '))
      end
    end
  end

  # Cancel subscription
  def cancel_subscription(subscription, immediate: true)
    return error_result('Subscription is already canceled') if subscription.status == 'canceled'

    if immediate
      subscription.status = 'canceled'
      subscription.canceled_at = Time.current
      
      if subscription.save
        success_result(subscription: subscription)
      else
        error_result(subscription.errors.full_messages.join(', '))
      end
    else
      # Schedule cancellation for end of period
      metadata = subscription.metadata || {}
      metadata['cancel_at_period_end'] = true
      subscription.metadata = metadata
      
      if subscription.save
        success_result(subscription: subscription, scheduled: true)
      else
        error_result(subscription.errors.full_messages.join(', '))
      end
    end
  end

  # Reactivate a canceled subscription
  def reactivate_subscription(subscription)
    return error_result('Subscription is not canceled') unless subscription.status == 'canceled'
    return error_result('Plan is inactive') unless subscription.plan&.active?

    subscription.status = 'active'
    subscription.canceled_at = nil
    subscription.current_period_start = Time.current
    subscription.current_period_end = calculate_period_end(subscription.plan.billing_interval)

    if subscription.save
      success_result(subscription: subscription)
    else
      error_result(subscription.errors.full_messages.join(', '))
    end
  end

  # Renew subscription for the next billing period
  def renew_subscription(subscription)
    return error_result('Subscription is not active') unless subscription.status == 'active'
    return error_result('Plan is inactive') unless subscription.plan&.active?

    # Apply scheduled plan change if exists
    if subscription.metadata&.dig('scheduled_plan_id')
      new_plan = Plan.find_by(id: subscription.metadata['scheduled_plan_id'])
      if new_plan&.active?
        subscription.plan = new_plan
        metadata = subscription.metadata.except('scheduled_plan_id')
        subscription.metadata = metadata
      end
    end

    # Extend the billing period
    subscription.current_period_start = Time.current
    subscription.current_period_end = calculate_period_end(subscription.plan.billing_interval)

    if subscription.save
      success_result(subscription: subscription)
    else
      error_result(subscription.errors.full_messages.join(', '))
    end
  end

  # Suspend subscription (e.g., for failed payment)
  def suspend_subscription(subscription, reason: nil)
    subscription.status = 'suspended'
    
    metadata = subscription.metadata || {}
    metadata['suspended_at'] = Time.current.iso8601
    metadata['suspension_reason'] = reason if reason
    subscription.metadata = metadata

    if subscription.save
      success_result(subscription: subscription)
    else
      error_result(subscription.errors.full_messages.join(', '))
    end
  end

  # Resume a suspended subscription
  def resume_subscription(subscription)
    return error_result('Subscription is not suspended') unless subscription.status == 'suspended'

    subscription.status = 'active'
    
    metadata = subscription.metadata || {}
    metadata.delete('suspended_at')
    metadata.delete('suspension_reason')
    subscription.metadata = metadata

    if subscription.save
      success_result(subscription: subscription)
    else
      error_result(subscription.errors.full_messages.join(', '))
    end
  end

  private

  def calculate_period_end(billing_interval)
    case billing_interval
    when 'monthly'
      1.month.from_now
    when 'yearly'
      1.year.from_now
    else
      1.month.from_now
    end
  end

  def calculate_proration(subscription, new_plan)
    # Calculate days remaining in current period
    total_days = (subscription.current_period_end - subscription.current_period_start).to_i / 1.day
    days_remaining = (subscription.current_period_end - Time.current).to_i / 1.day
    days_remaining = [days_remaining, 0].max # Ensure non-negative

    return 0 if total_days <= 0

    # Calculate the price difference prorated for remaining days
    price_difference = new_plan.price - subscription.plan.price
    (price_difference * days_remaining / total_days.to_f).round(2)
  end

  def success_result(**data)
    { success: true }.merge(data)
  end

  def error_result(message)
    { success: false, error: message }
  end
end
