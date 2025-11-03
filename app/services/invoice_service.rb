class InvoiceService
  attr_reader :tenant

  def initialize(tenant)
    @tenant = tenant
  end

  # Create invoice for a subscription's current billing period
  def create_invoice_for_subscription(subscription, tax_rate: 0.0)
    return error_result('Subscription must belong to the same tenant') unless subscription.tenant_id == tenant.id
    return error_result('Cannot invoice subscription during trial period') if subscription.trial? && subscription.trial_ends_at&.future?
    return error_result('Subscription must be active or trial to generate invoice') unless %w[active trial].include?(subscription.status)

    invoice = Invoice.new(
      tenant: tenant,
      subscription: subscription,
      status: 'draft',
      due_date: calculate_due_date(subscription),
      description: "#{subscription.plan.name} - #{subscription.plan.billing_interval.capitalize} subscription"
    )

    # Create line item for the subscription
    line_item = invoice.line_items.build(
      description: "#{subscription.plan.name} (#{subscription.current_period_start.to_date} - #{subscription.current_period_end.to_date})",
      quantity: 1.0,
      unit_price: subscription.plan.price,
      tax_rate: tax_rate
    )

    if invoice.save
      success_result(invoice: invoice)
    else
      error_result(invoice.errors.full_messages.join(', '))
    end
  end

  # Create proration invoice for plan changes mid-cycle
  def create_proration_invoice(subscription:, old_plan:, new_plan:, change_date: Time.current, tax_rate: 0.0)
    return error_result('Subscription must belong to the same tenant') unless subscription.tenant_id == tenant.id

    invoice = Invoice.new(
      tenant: tenant,
      subscription: subscription,
      status: 'draft',
      due_date: Time.current,
      description: "Plan change proration: #{old_plan.name} → #{new_plan.name}"
    )

    # Calculate credit for unused time on old plan
    unused_amount = calculate_proration(
      old_plan.price,
      subscription.current_period_start,
      subscription.current_period_end,
      change_date
    )

    # Add credit line item (negative amount)
    if unused_amount > 0
      invoice.line_items.build(
        description: "Credit for unused time on #{old_plan.name}",
        quantity: 1.0,
        unit_price: -unused_amount,
        tax_rate: tax_rate
      )
    end

    # Calculate charge for remaining time on new plan
    prorated_amount = calculate_proration(
      new_plan.price,
      subscription.current_period_start,
      subscription.current_period_end,
      change_date
    )

    # Add charge line item
    if prorated_amount > 0
      invoice.line_items.build(
        description: "Prorated charge for #{new_plan.name}",
        quantity: 1.0,
        unit_price: prorated_amount,
        tax_rate: tax_rate
      )
    end

    if invoice.save
      success_result(invoice: invoice)
    else
      error_result(invoice.errors.full_messages.join(', '))
    end
  end

  # Finalize a draft invoice (make it payable)
  def finalize_invoice(invoice)
    return error_result('Invoice must belong to the same tenant') unless invoice.tenant_id == tenant.id
    return error_result('Invoice is already finalized or paid') unless invoice.draft?

    if invoice.finalize!
      success_result(invoice: invoice)
    else
      error_result(invoice.errors.full_messages.join(', '))
    end
  end

  # Void an invoice (cancel it)
  def void_invoice(invoice)
    return error_result('Invoice must belong to the same tenant') unless invoice.tenant_id == tenant.id
    return error_result('Cannot void a paid invoice') if invoice.paid?

    if invoice.mark_void!
      success_result(invoice: invoice)
    else
      error_result('Failed to void invoice')
    end
  end

  private

  # Calculate prorated amount for a partial billing period
  # Returns the amount for the time remaining from proration_date to period_end
  def calculate_proration(plan_price, period_start, period_end, proration_date)
    return 0.0 if proration_date >= period_end
    return plan_price if proration_date <= period_start

    total_seconds = (period_end - period_start).to_f
    remaining_seconds = (period_end - proration_date).to_f
    
    return 0.0 if total_seconds <= 0
    
    (plan_price * (remaining_seconds / total_seconds)).round(2)
  end

  def calculate_due_date(subscription)
    case subscription.plan.billing_interval
    when 'monthly'
      30.days.from_now
    when 'yearly'
      14.days.from_now # Give more time for yearly payments
    when 'weekly'
      7.days.from_now
    else
      30.days.from_now
    end
  end

  def success_result(data = {})
    { success: true }.merge(data)
  end

  def error_result(message)
    { success: false, error: message }
  end
end
