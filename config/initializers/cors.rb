# Be sure to restart your server when you modify this file.

# Avoid CORS issues when API is called from the frontend app.
# Handle Cross-Origin Resource Sharing (CORS) in order to accept cross-origin Ajax requests.

# Read more: https://github.com/cyu/rack-cors

# frozen_string_literal: true

# CORS configuration
Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    # Configure allowed origins based on environment
    if Rails.env.development?
      # Allow localhost in development
      origins 'localhost:3000', 'localhost:3001', '127.0.0.1:3000'
    elsif Rails.env.test?
      # Allow any origin in test
      origins '*'
    else
      # In production, only allow specific domains
      origins ENV.fetch('ALLOWED_ORIGINS', '').split(',')
    end

    resource '*',
      headers: :any,
      methods: [:get, :post, :put, :patch, :delete, :options, :head],
      credentials: true,
      expose: ['X-Total-Count', 'X-Page', 'X-Per-Page']
  end
end
