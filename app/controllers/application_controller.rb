class ApplicationController < ActionController::API
  include ActionController::Cookies

  # Global error handling
  rescue_from StandardError, with: :handle_standard_error
  rescue_from ActiveRecord::RecordNotFound, with: :handle_not_found
  rescue_from ActiveRecord::RecordInvalid, with: :handle_invalid_record
  rescue_from ActionController::ParameterMissing, with: :handle_parameter_missing

  # Security filters
  before_action :validate_request_security
  before_action :log_security_event

  private

  def current_user
    @current_user ||= User.find_by(id: session[:user_id]) if session[:user_id]
  end

  def current_tenant
    current_user&.tenant
  end

  def logged_in?
    !!current_user
  end

  def authenticate_user!
    unless logged_in?
      render json: { error: 'Not authenticated' }, status: :unauthorized
    end
  end

  def require_admin!
    unless current_user&.role == 'admin'
      render json: { error: 'Forbidden' }, status: :forbidden
    end
  end

  def require_admin_or_owner!
    unless current_user&.admin? || current_user&.owner?
      render json: { error: 'Forbidden' }, status: :forbidden
    end
  end

  def user_json(user)
    user.as_json(except: [:password_digest])
  end

  def tenant_scoped(relation)
    relation.where(tenant_id: current_tenant.id)
  end

  def format_errors(record)
    errors = {}
    record.errors.each do |error|
      errors[error.attribute] = error.full_message
    end
    errors
  end

  # Error handlers
  def handle_standard_error(exception)
    AppLogger.error('Unhandled exception', {
      exception_class: exception.class.name,
      message: exception.message,
      backtrace: exception.backtrace.first(10),
      user_id: current_user&.id,
      tenant_id: current_tenant&.id,
      request_path: request.path,
      request_method: request.method,
      request_params: request.params.except('controller', 'action').to_json
    })

    render json: {
      error: 'Internal server error',
      message: Rails.env.production? ? 'An unexpected error occurred' : exception.message
    }, status: :internal_server_error
  end

  def handle_not_found(exception)
    AppLogger.warn('Record not found', {
      exception_class: exception.class.name,
      message: exception.message,
      user_id: current_user&.id,
      tenant_id: current_tenant&.id,
      request_path: request.path
    })

    render json: { error: 'Not found' }, status: :not_found
  end

  def handle_invalid_record(exception)
    AppLogger.warn('Invalid record', {
      exception_class: exception.class.name,
      message: exception.message,
      errors: exception.record.errors.full_messages,
      user_id: current_user&.id,
      tenant_id: current_tenant&.id
    })

    render json: {
      error: 'Validation failed',
      details: format_errors(exception.record)
    }, status: :unprocessable_entity
  end

  def handle_parameter_missing(exception)
    AppLogger.warn('Parameter missing', {
      exception_class: exception.class.name,
      message: exception.message,
      param: exception.param,
      user_id: current_user&.id
    })

    render json: {
      error: 'Parameter missing',
      parameter: exception.param
    }, status: :bad_request
  end

  # Security methods
  def validate_request_security
    # Skip for health checks
    return if request.path.start_with?('/health')

    # Validate SQL injection attempts in parameters
    params.each do |key, value|
      if value.is_a?(String) && contains_sql_injection?(value)
        AppLogger.warn('SQL injection attempt detected', {
          parameter: key,
          value: value,
          ip: request.ip,
          user_agent: request.user_agent
        })
        
        render json: { error: 'Invalid input detected' }, status: :bad_request
        return
      end
    end
  end

  def log_security_event
    # Log authentication attempts
    if %w[/login /signup].include?(request.path) && request.post?
      AppLogger.info('Authentication attempt', {
        path: request.path,
        ip: request.ip,
        user_agent: request.user_agent,
        success: logged_in?
      })
    end
  end

  def contains_sql_injection?(input)
    sql_patterns = [
      /('|(\\')|(;|(\*|\/))|(--|#)|(\s+(union|select|insert|update|delete|drop|create|alter|exec|execute)\s+))/i
    ]
    
    sql_patterns.any? { |pattern| input.match?(pattern) }
  end

  # Sanitize user input
  def sanitize_input(input)
    Security::Sanitizer.sanitize_input(input)
  end
end
