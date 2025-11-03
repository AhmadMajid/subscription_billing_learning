# frozen_string_literal: true

# Custom structured logger for the application
# Outputs logs in JSON format for easy parsing and analysis
class StructuredLogger
  attr_reader :logger

  def initialize(log_device = $stdout, level: :info)
    @logger = Logger.new(log_device)
    @logger.level = Logger.const_get(level.to_s.upcase)
    @logger.formatter = method(:json_formatter)
  end

  # Delegate level setter to the underlying logger
  def level=(new_level)
    @logger.level = new_level
  end

  # Delegate level getter to the underlying logger
  def level
    @logger.level
  end

  # Delegate formatter getter to the underlying logger
  def formatter
    @logger.formatter
  end

  # Delegate formatter setter to the underlying logger
  def formatter=(new_formatter)
    @logger.formatter = new_formatter
  end

  def info(message, **metadata)
    log(:info, message, metadata)
  end

  def warn(message, **metadata)
    log(:warn, message, metadata)
  end

  def error(message, **metadata)
    log(:error, message, metadata)
  end

  def debug(message, **metadata)
    log(:debug, message, metadata)
  end

  def fatal(message, **metadata)
    log(:fatal, message, metadata)
  end

  private

  def log(severity, message, metadata)
    @logger.public_send(severity) do
      build_log_entry(severity, message, metadata)
    end
  end

  def build_log_entry(severity, message, metadata)
    {
      timestamp: Time.current.iso8601(3),
      severity: severity.to_s.upcase,
      message: message,
      environment: Rails.env,
      hostname: Socket.gethostname,
      pid: Process.pid
    }.merge(metadata).to_json
  end

  def json_formatter(_severity, _datetime, _progname, msg)
    "#{msg}\n"
  end
end
