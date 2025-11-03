# frozen_string_literal: true

# Security middleware for request validation and protection
class SecurityMiddleware
  def initialize(app)
    @app = app
  end

  def call(env)
    request = ActionDispatch::Request.new(env)

    # Skip security checks for health endpoints
    if request.path.start_with?('/health')
      return @app.call(env)
    end

    # Validate request security
    validator = Security::RequestValidator.new(request)
    unless validator.valid?
      AppLogger.warn('Security validation failed', {
        ip: request.ip,
        path: request.path,
        errors: validator.errors,
        user_agent: request.user_agent
      })

      return security_error_response(validator.errors)
    end

    # Sanitize parameters
    if request.params.present?
      sanitized_params = Security::Sanitizer.sanitize_params(request.params)
      env['action_controller.parameters'] = ActionController::Parameters.new(sanitized_params)
    end

    @app.call(env)
  rescue SecurityError => e
    AppLogger.error('Security error', {
      error: e.message,
      ip: request.ip,
      path: request.path
    })

    security_error_response(['Security violation detected'])
  end

  private

  def security_error_response(errors)
    [
      400,
      { 'Content-Type' => 'application/json' },
      [{
        error: 'Security validation failed',
        details: errors
      }.to_json]
    ]
  end
end