# frozen_string_literal: true

# Security configuration for the application
Rails.application.configure do
  # Force HTTPS in production
  if Rails.env.production?
    config.force_ssl = true
    config.ssl_options = {
      redirect: {
        status: 301,
        port: 443
      }
    }
  end

  # Security headers
  config.security_headers = {
    'X-Frame-Options' => 'DENY',
    'X-Content-Type-Options' => 'nosniff',
    'X-XSS-Protection' => '1; mode=block',
    'Referrer-Policy' => 'strict-origin-when-cross-origin',
    'X-Permitted-Cross-Domain-Policies' => 'none'
  }
end

# Middleware to add security headers
class SecurityHeadersMiddleware
  def initialize(app)
    @app = app
  end

  def call(env)
    status, headers, response = @app.call(env)

    # Add security headers
    Rails.application.config.security_headers.each do |name, value|
      headers[name] = value
    end

    # Add Content Security Policy for API
    headers['Content-Security-Policy'] = "default-src 'none'; frame-ancestors 'none';"

    [status, headers, response]
  end
end

# Add security headers middleware
Rails.application.config.middleware.use SecurityHeadersMiddleware