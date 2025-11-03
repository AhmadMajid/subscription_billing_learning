# frozen_string_literal: true

# Rate limiting middleware
class RateLimitMiddleware
  RATE_LIMITS = {
    '/login' => { requests: 5, period: 300 }, # 5 requests per 5 minutes
    '/signup' => { requests: 3, period: 600 }, # 3 requests per 10 minutes
    '/password/reset-request' => { requests: 3, period: 900 }, # 3 requests per 15 minutes
    default: { requests: 100, period: 60 } # 100 requests per minute for other endpoints
  }.freeze

  def initialize(app)
    @app = app
  end

  def call(env)
    request = ActionDispatch::Request.new(env)
    
    # Skip rate limiting for health checks
    if request.path.start_with?('/health')
      return @app.call(env)
    end

    # Check rate limit
    if rate_limited?(request)
      AppLogger.warn('Rate limit exceeded', {
        ip: request.ip,
        path: request.path,
        user_agent: request.user_agent
      })

      return rate_limit_response
    end

    @app.call(env)
  end

  private

  def rate_limited?(request)
    limit_config = RATE_LIMITS[request.path] || RATE_LIMITS[:default]
    key = rate_limit_key(request)

    current_count = Sidekiq.redis do |conn|
      conn.get(key).to_i
    end

    if current_count >= limit_config[:requests]
      true
    else
      Sidekiq.redis do |conn|
        conn.multi do |multi|
          multi.incr(key)
          multi.expire(key, limit_config[:period])
        end
      end
      false
    end
  end

  def rate_limit_key(request)
    # Use IP and path for rate limiting
    "rate_limit:#{request.ip}:#{request.path}"
  end

  def rate_limit_response
    [
      429,
      {
        'Content-Type' => 'application/json',
        'Retry-After' => '60'
      },
      [{ 
        error: 'Rate limit exceeded',
        message: 'Too many requests. Please try again later.',
        retry_after: 60
      }.to_json]
    ]
  end
end