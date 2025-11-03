# Background Jobs with Sidekiq

This application uses Sidekiq for background job processing.

## Workers

### SubscriptionRenewalWorker
- **Queue**: critical
- **Purpose**: Renews subscriptions when their billing period ends
- **Usage**: `SubscriptionRenewalWorker.perform_async(subscription_id)`

### InvoiceGenerationWorker
- **Queue**: default
- **Purpose**: Generates invoices for subscriptions
- **Usage**: `InvoiceGenerationWorker.perform_async(subscription_id)`

### PaymentReminderWorker
- **Queue**: low
- **Purpose**: Sends payment reminders for upcoming due invoices
- **Usage**: `PaymentReminderWorker.perform_async(invoice_id)`

### ExpiredSubscriptionCleanupWorker
- **Queue**: low
- **Purpose**: Marks expired subscriptions based on current_period_end and trial_ends_at
- **Usage**: `ExpiredSubscriptionCleanupWorker.perform_async`

### ScheduledJobsWorker
- **Queue**: default
- **Purpose**: Orchestrates scheduled recurring tasks
- **Usage**: `ScheduledJobsWorker.perform_async(job_type)`
- **Job Types**: 
  - `renewal_check` - Process subscription renewals
  - `invoice_generation` - Generate invoices for upcoming periods
  - `payment_reminders` - Send payment reminders
  - `cleanup_expired` - Clean up expired subscriptions

## Rake Tasks

```bash
# Schedule all recurring jobs
bundle exec rails jobs:schedule

# Process subscription renewals
bundle exec rails jobs:process_renewals

# Generate invoices
bundle exec rails jobs:generate_invoices

# Send payment reminders
bundle exec rails jobs:payment_reminders

# Clean up expired subscriptions
bundle exec rails jobs:cleanup_expired
```

## Running Sidekiq

### Development
```bash
bundle exec sidekiq -C config/sidekiq.yml
```

### Production
```bash
bundle exec sidekiq -C config/sidekiq.yml -e production -d
```

## Monitoring

Access the Sidekiq Web UI at: `http://localhost:3000/sidekiq`

**Note**: In production, protect the Sidekiq Web UI with authentication.

## Configuration

- Redis URL: Set `REDIS_URL` environment variable (default: `redis://localhost:6379/0`)
- Concurrency: Configured in `config/sidekiq.yml`
- Queues: 
  - **critical**: High priority jobs (renewals)
  - **default**: Normal priority jobs (invoice generation, scheduling)
  - **low**: Low priority jobs (reminders, cleanup)

## Scheduling with Cron

In production, use cron to trigger the scheduled jobs:

```cron
# Run renewal checks every hour
0 * * * * cd /app && bundle exec rails jobs:process_renewals

# Run invoice generation daily at 2 AM
0 2 * * * cd /app && bundle exec rails jobs:generate_invoices

# Run payment reminders daily at 9 AM
0 9 * * * cd /app && bundle exec rails jobs:payment_reminders

# Run cleanup daily at 1 AM
0 1 * * * cd /app && bundle exec rails jobs:cleanup_expired
```

Or use the `jobs:schedule` task in a scheduler like Heroku Scheduler or AWS EventBridge.
