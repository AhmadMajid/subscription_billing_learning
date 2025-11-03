# frozen_string_literal: true

# Production security configuration
Rails.application.configure do
  # Force SSL
  config.force_ssl = true

  # Security headers
  config.force_ssl = true
  config.ssl_options = {
    hsts: {
      expires: 1.year,
      subdomains: true,
      preload: true
    }
  }

  # Session security
  config.session_store :cookie_store,
    key: '_subscription_billing_session_prod',
    secure: true,
    httponly: true,
    same_site: :strict

  # Additional security headers will be added by SecurityHeadersMiddleware
end