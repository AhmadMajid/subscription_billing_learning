# frozen_string_literal: true

# Middleware to log all HTTP requests
class RequestLoggingMiddleware
  def initialize(app)
    @app = app
  end

  def call(env)
    request = ActionDispatch::Request.new(env)
    start_time = Time.current

    status, headers, response = @app.call(env)

    duration = ((Time.current - start_time) * 1000).round(2) # Convert to milliseconds
    user = env['warden']&.user

    AppLogger.info('HTTP Request',
      method: request.method,
      path: request.path,
      status: status,
      duration_ms: duration,
      ip: request.ip,
      user_agent: request.user_agent,
      user_id: user&.id,
      tenant_id: user&.tenant_id
    )

    [status, headers, response]
  rescue StandardError => e
    AppLogger.error('Request failed',
      exception: e.class.name,
      message: e.message,
      path: request.path,
      method: request.method
    )
    raise
  end
end
