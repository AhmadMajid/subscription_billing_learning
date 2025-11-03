class ScheduledJobsWorker
  include Sidekiq::Worker
  
  sidekiq_options queue: :default, retry: 1

  def perform(job_type)
    case job_type
    when 'renewal_check'
      process_renewal_checks
    when 'invoice_generation'
      process_invoice_generation
    when 'payment_reminders'
      process_payment_reminders
    when 'cleanup_expired'
      ExpiredSubscriptionCleanupWorker.perform_async
    else
      Rails.logger.error("Unknown scheduled job type: #{job_type}")
    end
  end

  private

  def process_renewal_checks
    # Find subscriptions that are due for renewal (current_period_end is today or past)
    subscriptions = Subscription.active
                                .where('current_period_end <= ?', Time.current)
    
    count = 0
    subscriptions.find_each do |subscription|
      SubscriptionRenewalWorker.perform_async(subscription.id)
      count += 1
    end
    
    Rails.logger.info("Queued #{count} subscription renewals")
    count
  end

  def process_invoice_generation
    # Find active subscriptions that need invoices generated
    # In a real app, you might check for subscriptions without invoices for the current period
    subscriptions = Subscription.active
                                .where('current_period_end > ?', Time.current)
                                .where('current_period_end <= ?', 7.days.from_now)
    
    count = 0
    subscriptions.find_each do |subscription|
      # Check if invoice already exists for this period
      existing_invoice = Invoice.where(
        subscription_id: subscription.id,
        status: ['draft', 'open']
      ).where('created_at >= ?', subscription.current_period_start).first
      
      unless existing_invoice
        InvoiceGenerationWorker.perform_async(subscription.id)
        count += 1
      end
    end
    
    Rails.logger.info("Queued #{count} invoice generations")
    count
  end

  def process_payment_reminders
    # Find open invoices due within the next 7 days that haven't been reminded recently
    invoices = Invoice.where(status: 'open')
                     .where('due_date <= ?', 7.days.from_now)
                     .where('due_date > ?', Time.current)
    
    count = 0
    invoices.find_each do |invoice|
      # Check if reminder was already sent in the last 24 hours
      metadata = invoice.metadata || {}
      last_reminder = metadata['reminder_sent_at']
      
      if last_reminder.nil? || Time.parse(last_reminder) < 24.hours.ago
        PaymentReminderWorker.perform_async(invoice.id)
        count += 1
      end
    end
    
    Rails.logger.info("Queued #{count} payment reminders")
    count
  end
end
