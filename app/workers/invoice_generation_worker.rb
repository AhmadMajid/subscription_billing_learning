class InvoiceGenerationWorker
  include Sidekiq::Worker
  
  sidekiq_options queue: :default, retry: 3

  def perform(subscription_id)
    subscription = Subscription.find(subscription_id)
    tenant = subscription.tenant
    service = InvoiceService.new(tenant)
    
    result = service.create_invoice_for_subscription(subscription)
    
    unless result[:success]
      Rails.logger.error("Failed to generate invoice for subscription #{subscription_id}: #{result[:error]}")
      raise "Invoice generation failed: #{result[:error]}"
    end
    
    Rails.logger.info("Successfully generated invoice #{result[:invoice].id} for subscription #{subscription_id}")
  rescue ActiveRecord::RecordNotFound => e
    Rails.logger.error("Subscription not found: #{subscription_id}")
    # Don't retry if subscription doesn't exist
  end
end
