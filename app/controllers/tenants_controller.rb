class TenantsController < ApplicationController
  before_action :authenticate_user!
  before_action :require_admin_or_owner!, only: [:show, :update]
  before_action :require_owner!, only: [:destroy]
  before_action :set_tenant

  def show
    render json: tenant_json, status: :ok
  end

  def update
    if @tenant.update(tenant_params)
      render json: tenant_json, status: :ok
    else
      render json: { errors: format_errors(@tenant) }, status: :unprocessable_entity
    end
  end

  def destroy
    @tenant.update(status: 'inactive')
    @tenant.users.update_all(status: 'inactive')
    head :no_content
  end

  private

  def set_tenant
    # Only allow accessing own tenant
    requested_id = params[:id].to_i
    if current_tenant&.id != requested_id
      return render json: { error: 'Tenant not found' }, status: :not_found
    end
    
    @tenant = current_tenant
    unless @tenant
      render json: { error: 'Tenant not found' }, status: :not_found
    end
  end

  def tenant_params
    params.require(:tenant).permit(:name, :slug)
  end

  def tenant_json
    json = @tenant.as_json
    json['users_count'] = @tenant.users.count
    json
  end

  def require_owner!
    unless current_user&.owner?
      render json: { error: 'Forbidden' }, status: :forbidden
    end
  end
end
