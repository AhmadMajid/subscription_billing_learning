class ExpiredSubscriptionCleanupWorker
  include Sidekiq::Worker
  
  sidekiq_options queue: :low, retry: 2

  def perform
    # Find subscriptions that have expired but are still marked as active
    expired_count = 0
    
    Subscription.active.find_each do |subscription|
      if subscription.current_period_end < Time.current
        # Subscription period has ended, check if it should be marked as expired
        subscription.update!(status: 'expired')
        expired_count += 1
        Rails.logger.info("Marked subscription #{subscription.id} as expired")
      end
    end
    
    # Find trial subscriptions that have expired
    trial_expired_count = 0
    
    Subscription.where(status: 'trial').find_each do |subscription|
      if subscription.trial_ends_at.present? && subscription.trial_ends_at < Time.current
        subscription.update!(status: 'expired')
        trial_expired_count += 1
        Rails.logger.info("Marked trial subscription #{subscription.id} as expired")
      end
    end
    
    Rails.logger.info("Cleanup complete: #{expired_count} active subscriptions expired, #{trial_expired_count} trial subscriptions expired")
    
    { 
      expired_active: expired_count, 
      expired_trial: trial_expired_count,
      total: expired_count + trial_expired_count
    }
  end
end
