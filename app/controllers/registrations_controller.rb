class RegistrationsController < ApplicationController
  def create
    if params[:tenant].present?
      create_with_tenant
    else
      create_with_existing_tenant
    end
  end

  private

  def create_with_tenant
    user = nil
    tenant = Tenant.new(tenant_params)

    ActiveRecord::Base.transaction do
      if tenant.save
        user = tenant.users.build(user_params.merge(role: 'owner'))
        
        if user.save
          session[:user_id] = user.id
          render json: { 
            user: user_json(user),
            tenant: { id: tenant.id, name: tenant.name, slug: tenant.slug }
          }, status: :created
        else
          raise ActiveRecord::Rollback
        end
      else
        render json: { errors: { tenant: tenant.errors.full_messages } }, status: :unprocessable_entity
        raise ActiveRecord::Rollback
      end
    end

    # Handle user validation errors if tenant saved but user didn't
    if tenant.persisted? && user && !user.persisted?
      formatted_errors = {}
      user.errors.each { |error| formatted_errors[error.attribute] = error.full_message }
      render json: { errors: formatted_errors }, status: :unprocessable_entity
    end
  end

  def create_with_existing_tenant
    user = User.new(user_params)
    user.role = 'user'
    user.status = 'active'

    if user.save
      session[:user_id] = user.id
      render json: { user: user_json(user) }, status: :created
    else
      errors = {}
      user.errors.each do |error|
        errors[error.attribute] = error.full_message
      end

      render json: { errors: errors }, status: :unprocessable_entity
    end
  end

  def user_params
    params.require(:user).permit(:email, :password, :password_confirmation, :first_name, :last_name, :tenant_id)
  end

  def tenant_params
    params.require(:tenant).permit(:name, :slug)
  end
end
