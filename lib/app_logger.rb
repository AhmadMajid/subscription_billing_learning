# frozen_string_literal: true

# Application-wide logger instance
# Use AppLogger for all logging throughout the application
module AppLogger
  class << self
    def logger
      @logger ||= StructuredLogger.new(
        Rails.root.join('log', "#{Rails.env}.log"),
        level: log_level
      )
    end

    def info(message, **metadata)
      logger.info(message, **metadata)
    end

    def warn(message, **metadata)
      logger.warn(message, **metadata)
    end

    def error(message, **metadata)
      logger.error(message, **metadata)
    end

    def debug(message, **metadata)
      logger.debug(message, **metadata)
    end

    def fatal(message, **metadata)
      logger.fatal(message, **metadata)
    end

    # Log request information
    def log_request(request, user: nil, duration: nil)
      info('HTTP Request', request_data(request, user, duration))
    end

    # Log errors with full context
    def log_error(error, context: {})
      error('Application Error',
            error_class: error.class.name,
            error_message: error.message,
            backtrace: error.backtrace&.first(10),
            **context)
    end

    # Log database queries
    def log_query(sql, duration)
      debug('Database Query',
            sql: sql,
            duration_ms: duration.round(2))
    end

    # Log background job execution
    def log_job(job_class, action, **metadata)
      info('Background Job',
           job: job_class,
           action: action,
           **metadata)
    end

    private

    def log_level
      ENV.fetch('LOG_LEVEL', 'info').to_sym
    end

    def request_data(request, user, duration)
      {
        method: request.method,
        path: request.path,
        params: filtered_params(request.params),
        ip: request.remote_ip,
        user_agent: request.user_agent,
        user_id: user&.id,
        tenant_id: user&.tenant_id,
        duration_ms: duration&.round(2)
      }
    end

    def filtered_params(params)
      params.except('controller', 'action', 'password', 'password_confirmation')
    end
  end
end
