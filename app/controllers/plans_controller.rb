class PlansController < ApplicationController
  before_action :authenticate_user!, except: [:index, :show]
  before_action :require_admin!, only: [:create, :update, :destroy]
  before_action :set_plan, only: [:show, :update, :destroy]

  def index
    plans = Plan.where(active: true).order(price: :asc)
    render json: plans, status: :ok
  end

  def show
    unless @plan.active?
      return render json: { error: 'Plan not found' }, status: :not_found
    end
    
    render json: @plan, status: :ok
  end

  def create
    plan = Plan.new(plan_params)
    plan.active = true

    if plan.save
      render json: plan, status: :created
    else
      render json: { errors: format_errors(plan) }, status: :unprocessable_entity
    end
  end

  def update
    # Prevent changing billing_interval for existing plans
    update_params = plan_params.except(:billing_interval)
    
    if @plan.update(update_params)
      render json: @plan, status: :ok
    else
      render json: { errors: format_errors(@plan) }, status: :unprocessable_entity
    end
  end

  def destroy
    # Check for active subscriptions
    if @plan.subscriptions.where(status: 'active').exists?
      return render json: { 
        error: 'Cannot delete plan with active subscriptions' 
      }, status: :unprocessable_entity
    end

    @plan.update(active: false)
    head :no_content
  end

  private

  def set_plan
    @plan = Plan.find_by(id: params[:id])
    unless @plan
      render json: { error: 'Plan not found' }, status: :not_found
    end
  end

  def plan_params
    params.require(:plan).permit(
      :name, 
      :description, 
      :price, 
      :billing_interval, 
      :trial_period_days,
      :active,
      features: {}
    )
  end
end
