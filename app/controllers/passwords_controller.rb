class PasswordsController < ApplicationController
  before_action :authenticate_user!, only: [:change]

  def reset_request
    unless params[:email].present?
      return render json: { error: "Email is required" }, status: :bad_request
    end

    render json: { message: "If that email exists, we sent password reset instructions" }, status: :ok
  end

  def change
    return if performed?

    unless params[:current_password].present? && params[:new_password].present? && params[:new_password_confirmation].present?
      return render json: { error: "Current password, new password, and confirmation are required" }, status: :bad_request
    end

    unless current_user.authenticate(params[:current_password])
      return render json: { error: "Current password is incorrect" }, status: :unauthorized
    end

    current_user.password = params[:new_password]
    current_user.password_confirmation = params[:new_password_confirmation]

    if current_user.save
      render json: { message: "Password changed successfully" }, status: :ok
    else
      errors = {}
      current_user.errors.each do |error|
        errors[error.attribute] = error.full_message
      end

      render json: { errors: errors }, status: :unprocessable_entity
    end
  end
end
