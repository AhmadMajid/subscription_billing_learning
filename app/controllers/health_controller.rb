# frozen_string_literal: true

# Health check endpoint for monitoring and load balancers
class HealthController < ApplicationController
  # No authentication required for health checks

  # GET /health - Basic health check
  def show
    render json: {
      status: 'ok',
      timestamp: Time.current.iso8601,
      environment: Rails.env,
      version: app_version
    }
  end

  # GET /health/readiness - Readiness probe (checks dependencies)
  def readiness
    checks = {
      database: check_database,
      redis: check_redis,
      sidekiq: check_sidekiq
    }

    all_healthy = checks.values.all? { |check| check[:status] == 'ok' }

    status_code = all_healthy ? :ok : :service_unavailable

    render json: {
      status: all_healthy ? 'ready' : 'not_ready',
      timestamp: Time.current.iso8601,
      checks: checks
    }, status: status_code
  end

  # GET /health/liveness - Liveness probe (basic app health)
  def liveness
    render json: {
      status: 'alive',
      timestamp: Time.current.iso8601,
      uptime_seconds: uptime
    }
  end

  # GET /health/metrics - Application metrics
  def metrics
    # Require authentication for metrics
    unless logged_in?
      render json: { error: 'Not authenticated' }, status: :unauthorized
      return
    end

    render json: {
      timestamp: Time.current.iso8601,
      metrics: {
        database: database_metrics,
        cache: cache_metrics,
        jobs: job_metrics,
        application: application_metrics
      }
    }
  end

  private

  def check_database
    start = Time.current
    ActiveRecord::Base.connection.execute('SELECT 1')
    duration = ((Time.current - start) * 1000).round(2)

    {
      status: 'ok',
      response_time_ms: duration
    }
  rescue StandardError => e
    {
      status: 'error',
      error: e.message
    }
  end

  def check_redis
    start = Time.current
    Sidekiq.redis { |conn| conn.ping }
    duration = ((Time.current - start) * 1000).round(2)

    {
      status: 'ok',
      response_time_ms: duration
    }
  rescue StandardError => e
    {
      status: 'error',
      error: e.message
    }
  end

  def check_sidekiq
    stats = Sidekiq::Stats.new

    {
      status: 'ok',
      processed: stats.processed,
      failed: stats.failed,
      enqueued: stats.enqueued,
      scheduled: stats.scheduled_size,
      retry: stats.retry_size,
      dead: stats.dead_size
    }
  rescue StandardError => e
    {
      status: 'error',
      error: e.message
    }
  end

  def database_metrics
    {
      pool_size: ActiveRecord::Base.connection_pool.size,
      active_connections: ActiveRecord::Base.connection_pool.connections.count,
      tables: {
        tenants: Tenant.count,
        users: User.count,
        plans: Plan.count,
        subscriptions: Subscription.count,
        invoices: Invoice.count,
        payments: Payment.count
      }
    }
  rescue StandardError => e
    { error: e.message }
  end

  def cache_metrics
    stats = Sidekiq.redis { |conn| conn.info }

    {
      redis_version: stats['redis_version'],
      used_memory: stats['used_memory_human'],
      connected_clients: stats['connected_clients'],
      total_commands_processed: stats['total_commands_processed']
    }
  rescue StandardError => e
    { error: e.message }
  end

  def job_metrics
    stats = Sidekiq::Stats.new

    {
      processed: stats.processed,
      failed: stats.failed,
      enqueued: stats.enqueued,
      scheduled: stats.scheduled_size,
      retry: stats.retry_size,
      dead: stats.dead_size,
      queues: Sidekiq::Queue.all.map do |queue|
        {
          name: queue.name,
          size: queue.size,
          latency: queue.latency.round(2)
        }
      end
    }
  rescue StandardError => e
    { error: e.message }
  end

  def application_metrics
    {
      environment: Rails.env,
      ruby_version: RUBY_VERSION,
      rails_version: Rails.version,
      uptime_seconds: uptime,
      process_id: Process.pid,
      hostname: Socket.gethostname
    }
  end

  def uptime
    (Time.current - start_time).to_i
  end

  def start_time
    @start_time ||= File.stat(Rails.root.join('tmp', 'pids', 'server.pid')).mtime
  rescue Errno::ENOENT
    Time.current
  end

  def app_version
    ENV.fetch('APP_VERSION', 'development')
  end
end
