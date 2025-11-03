class SubscriptionsController < ApplicationController
  before_action :authenticate_user!
  before_action :require_admin_or_owner!
  before_action :set_subscription, only: [:show, :update, :destroy, :reactivate]

  def index
    subscriptions = tenant_scoped(Subscription).includes(:plan)
    render json: subscriptions.map { |s| subscription_json(s) }, status: :ok
  end

  def show
    render json: subscription_json(@subscription), status: :ok
  end

  def create
    service = SubscriptionService.new(current_tenant)
    plan = Plan.find_by(id: subscription_params[:plan_id])
    
    return render_plan_not_found unless plan

    result = service.create_subscription(
      plan: plan,
      user: current_user
    )

    if result[:success]
      render json: subscription_json(result[:subscription]), status: :created
    else
      render json: { error: result[:error] }, status: :unprocessable_entity
    end
  end

  def update
    service = SubscriptionService.new(current_tenant)
    
    # Handle plan change (upgrade/downgrade)
    if params[:subscription][:plan_id].present?
      new_plan = Plan.find_by(id: params[:subscription][:plan_id])
      return render_plan_not_found unless new_plan
      
      # Determine if it's an upgrade or downgrade
      is_upgrade = new_plan.price >= @subscription.plan.price
      
      # Use appropriate service method
      result = if is_upgrade
                 service.upgrade_subscription(@subscription, new_plan)
               else
                 service.downgrade_subscription(@subscription, new_plan, immediate: true)
               end
      
      if result[:success]
        return render json: subscription_json(@subscription), status: :ok
      else
        return render json: { error: result[:error] }, status: :unprocessable_entity
      end
    end

    # Admin can change status directly (suspend/resume)
    if params[:subscription][:status].present? && current_user.role == 'admin'
      new_status = params[:subscription][:status]
      
      # Validate status transition
      if @subscription.status == 'canceled' && new_status == 'active'
        return render json: { 
          error: 'Cannot reactivate canceled subscription. Use reactivate endpoint.' 
        }, status: :unprocessable_entity
      end
      
      # Handle suspend/resume through service
      result = case new_status
               when 'suspended'
                 service.suspend_subscription(@subscription)
               when 'active'
                 @subscription.status == 'suspended' ? service.resume_subscription(@subscription) : { success: false, error: 'Invalid status transition' }
               else
                 # Allow direct status updates for backward compatibility
                 if @subscription.update(status: new_status)
                   { success: true, subscription: @subscription }
                 else
                   { success: false, error: @subscription.errors.full_messages.join(', ') }
                 end
               end
      
      if result[:success]
        return render json: subscription_json(@subscription), status: :ok
      else
        return render json: { error: result[:error] }, status: :unprocessable_entity
      end
    end

    render json: { error: 'No valid update parameters provided' }, status: :unprocessable_entity
  end

  def destroy
    service = SubscriptionService.new(current_tenant)
    result = service.cancel_subscription(@subscription, immediate: true)

    if result[:success]
      render json: subscription_json(@subscription), status: :ok
    else
      render json: { error: result[:error] }, status: :unprocessable_entity
    end
  end

  def reactivate
    service = SubscriptionService.new(current_tenant)
    result = service.reactivate_subscription(@subscription)

    if result[:success]
      render json: subscription_json(@subscription), status: :ok
    else
      render json: { error: result[:error] }, status: :unprocessable_entity
    end
  end

  private

  def set_subscription
    @subscription = tenant_scoped(Subscription).find_by(id: params[:id])
    unless @subscription
      render json: { error: 'Subscription not found' }, status: :not_found
    end
  end

  def subscription_params
    params.require(:subscription).permit(:plan_id)
  end

  def subscription_json(subscription)
    json = subscription.as_json
    json['plan'] = subscription.plan.as_json
    json
  end

  def render_plan_not_found
    render json: { error: 'Plan not found or inactive' }, status: :unprocessable_entity
  end
end
