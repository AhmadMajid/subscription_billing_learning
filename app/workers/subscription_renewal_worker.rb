class SubscriptionRenewalWorker
  include Sidekiq::Worker
  
  sidekiq_options queue: :critical, retry: 3

  def perform(subscription_id)
    subscription = Subscription.find(subscription_id)
    tenant = subscription.tenant
    service = SubscriptionService.new(tenant)
    
    result = service.renew_subscription(subscription)
    
    unless result[:success]
      Rails.logger.error("Failed to renew subscription #{subscription_id}: #{result[:error]}")
      raise "Subscription renewal failed: #{result[:error]}"
    end
    
    Rails.logger.info("Successfully renewed subscription #{subscription_id}")
  rescue ActiveRecord::RecordNotFound => e
    Rails.logger.error("Subscription not found: #{subscription_id}")
    # Don't retry if subscription doesn't exist
  end
end
