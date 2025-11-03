class SessionsController < ApplicationController
  def create
    unless params[:email].present? && params[:password].present?
      return render json: { error: 'Email and password are required' }, status: :bad_request
    end

    user = User.find_by('LOWER(email) = ?', params[:email].downcase)

    if user && user.authenticate(params[:password])
      if user.status == 'inactive'
        return render json: { error: 'Account is not active' }, status: :forbidden
      elsif user.status == 'suspended'
        return render json: { error: 'Account is suspended' }, status: :forbidden
      end

      session[:user_id] = user.id
      user.update_last_login!

      render json: { user: user_json(user) }, status: :ok
    else
      render json: { error: 'Invalid email or password' }, status: :unauthorized
    end
  end

  def destroy
    session[:user_id] = nil
    render json: { message: 'Logged out successfully' }, status: :ok
  end

  def show
    authenticate_user!
    return if performed?

    render json: { user: user_json(current_user) }, status: :ok
  end
end
