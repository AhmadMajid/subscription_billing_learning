# frozen_string_literal: true

module Security
  # Input sanitization helpers
  module Sanitizer
    extend self

    # Sanitize user input to prevent XSS and other attacks
    def sanitize_input(input)
      return input unless input.is_a?(String)

      # Remove potentially dangerous characters
      input.gsub(/[<>'"&]/) do |match|
        case match
        when '<' then '&lt;'
        when '>' then '&gt;'
        when '"' then '&quot;'
        when "'" then '&#x27;'
        when '&' then '&amp;'
        end
      end
    end

    # Sanitize hash of parameters
    def sanitize_params(params)
      case params
      when Hash
        params.transform_values { |v| sanitize_params(v) }
      when Array
        params.map { |v| sanitize_params(v) }
      when String
        sanitize_input(params)
      else
        params
      end
    end

    # Validate email format
    def valid_email?(email)
      email.match?(/\A[\w+\-.]+@[a-z\d\-]+(\.[a-z\d\-]+)*\.[a-z]+\z/i)
    end

    # Validate URL format
    def valid_url?(url)
      uri = URI.parse(url)
      %w[http https].include?(uri.scheme)
    rescue URI::InvalidURIError
      false
    end

    # Remove SQL injection patterns
    def sanitize_sql_input(input)
      return input unless input.is_a?(String)

      # Remove common SQL injection patterns
      dangerous_patterns = [
        /--/,           # SQL comments
        /;/,            # Statement terminator
        /\bunion\b/i,   # UNION attacks
        /\bselect\b/i,  # SELECT statements
        /\binsert\b/i,  # INSERT statements
        /\bupdate\b/i,  # UPDATE statements
        /\bdelete\b/i,  # DELETE statements
        /\bdrop\b/i,    # DROP statements
        /\bexec\b/i,    # EXEC statements
        /\bscript\b/i   # Script tags
      ]

      dangerous_patterns.each do |pattern|
        input = input.gsub(pattern, '')
      end

      input.strip
    end
  end

  # Security validator for API requests
  class RequestValidator
    attr_reader :request, :errors

    def initialize(request)
      @request = request
      @errors = []
    end

    def valid?
      validate_content_type
      validate_content_length
      validate_user_agent
      validate_headers
      
      errors.empty?
    end

    private

    def validate_content_type
      return unless request.post? || request.put? || request.patch?

      content_type = request.content_type
      allowed_types = [
        'application/json',
        'application/x-www-form-urlencoded',
        'multipart/form-data'
      ]

      unless allowed_types.any? { |type| content_type&.include?(type) }
        errors << 'Invalid content type'
      end
    end

    def validate_content_length
      max_size = 10.megabytes
      content_length = request.content_length

      if content_length && content_length > max_size
        errors << 'Request body too large'
      end
    end

    def validate_user_agent
      user_agent = request.user_agent

      if user_agent.blank?
        errors << 'User agent required'
      elsif user_agent.length > 500
        errors << 'User agent too long'
      end
    end

    def validate_headers
      # Check for suspicious headers
      suspicious_headers = %w[
        X-Original-URL
        X-Rewrite-URL
        X-Forwarded-Host
      ]

      suspicious_headers.each do |header|
        if request.headers[header].present?
          errors << "Suspicious header: #{header}"
        end
      end
    end
  end
end