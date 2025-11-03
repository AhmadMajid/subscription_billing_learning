class PaymentReminderWorker
  include Sidekiq::Worker
  
  sidekiq_options queue: :low, retry: 2

  def perform(invoice_id)
    invoice = Invoice.find(invoice_id)
    
    # Skip if invoice is not open or already paid
    return unless invoice.open? && invoice.due_date.present?
    
    # Calculate days until due
    days_until_due = (invoice.due_date.to_date - Date.current).to_i
    
    # Log reminder sent
    Rails.logger.info("Payment reminder sent for invoice #{invoice_id}, due in #{days_until_due} days")
    
    # In a real app, you would send an email here
    # PaymentReminderMailer.reminder(invoice).deliver_now
    
    # Update invoice metadata to track reminder sent
    metadata = invoice.metadata || {}
    metadata['reminder_sent_at'] = Time.current.iso8601
    metadata['reminder_days_before_due'] = days_until_due
    invoice.update!(metadata: metadata)
    
  rescue ActiveRecord::RecordNotFound => e
    Rails.logger.error("Invoice not found: #{invoice_id}")
    # Don't retry if invoice doesn't exist
  end
end
