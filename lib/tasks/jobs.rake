namespace :jobs do
  desc "Schedule recurring subscription management jobs"
  task schedule: :environment do
    puts "Scheduling recurring jobs..."
    
    # Schedule renewal checks (runs every hour)
    ScheduledJobsWorker.perform_async('renewal_check')
    puts "✓ Scheduled renewal checks"
    
    # Schedule invoice generation (runs daily)
    ScheduledJobsWorker.perform_async('invoice_generation')
    puts "✓ Scheduled invoice generation"
    
    # Schedule payment reminders (runs daily)
    ScheduledJobsWorker.perform_async('payment_reminders')
    puts "✓ Scheduled payment reminders"
    
    # Schedule expired subscription cleanup (runs daily)
    ScheduledJobsWorker.perform_async('cleanup_expired')
    puts "✓ Scheduled expired subscription cleanup"
    
    puts "\nAll jobs scheduled successfully!"
  end

  desc "Process subscription renewals"
  task process_renewals: :environment do
    ScheduledJobsWorker.new.perform('renewal_check')
  end

  desc "Generate invoices for upcoming billing periods"
  task generate_invoices: :environment do
    ScheduledJobsWorker.new.perform('invoice_generation')
  end

  desc "Send payment reminders for upcoming due invoices"
  task payment_reminders: :environment do
    ScheduledJobsWorker.new.perform('payment_reminders')
  end

  desc "Clean up expired subscriptions"
  task cleanup_expired: :environment do
    ExpiredSubscriptionCleanupWorker.new.perform
  end
end
