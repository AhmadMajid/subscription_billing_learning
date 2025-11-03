class UsersController < ApplicationController
  before_action :authenticate_user!
  before_action :set_user, only: [:show, :update, :destroy]

  def index
    return render_forbidden unless can_manage_users?
    
    users = tenant_scoped(User.all)
    render json: users.map { |u| user_json(u) }, status: :ok
  end

  def show
    return render_forbidden unless can_view_user?
    
    render json: user_json(@user), status: :ok
  end

  def create
    return render_forbidden unless can_manage_users?
    
    user = current_tenant.users.build(user_params)
    user.role = 'user'
    user.status = 'active'

    if user.save
      render json: user_json(user), status: :created
    else
      render json: { errors: format_errors(user) }, status: :unprocessable_entity
    end
  end

  def update
    return render_forbidden unless can_update_user?
    
    update_params = user_update_params

    if @user.update(update_params)
      render json: user_json(@user), status: :ok
    else
      render json: { errors: format_errors(@user) }, status: :unprocessable_entity
    end
  end

  def destroy
    return render_forbidden unless can_manage_users?
    
    if @user.id == current_user.id
      return render json: { error: 'Cannot delete yourself' }, status: :unprocessable_entity
    end

    @user.update(status: 'inactive')
    head :no_content
  end

  private

  def set_user
    @user = tenant_scoped(User).find_by(id: params[:id])
    unless @user
      render json: { error: 'User not found' }, status: :not_found
    end
  end

  def user_params
    params.require(:user).permit(:email, :password, :password_confirmation, :first_name, :last_name)
  end

  def user_update_params
    permitted_params = [:email, :first_name, :last_name]
    
    # Only admin/owner can change role and status
    if current_user.admin? || current_user.owner?
      permitted_params += [:role, :status]
    end
    
    params.require(:user).permit(*permitted_params)
  end

  def can_manage_users?
    current_user.admin? || current_user.owner?
  end

  def can_view_user?
    can_manage_users? || @user.id == current_user.id
  end

  def can_update_user?
    can_manage_users? || @user.id == current_user.id
  end

  def render_forbidden
    render json: { error: 'Forbidden' }, status: :forbidden
  end
end
