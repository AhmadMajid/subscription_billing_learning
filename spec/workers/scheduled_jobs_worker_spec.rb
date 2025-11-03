require 'rails_helper'

RSpec.describe ScheduledJobsWorker, type: :worker do
  let(:tenant) { create(:tenant) }
  let(:plan) { create(:plan, price: 99.99) }

  describe '#perform' do
    context 'with renewal_check job type' do
      it 'enqueues the job' do
        Sidekiq::Testing.fake! do
          expect {
            ScheduledJobsWorker.perform_async('renewal_check')
          }.to change(ScheduledJobsWorker.jobs, :size).by(1)
        end
      end

      it 'queues renewal workers for subscriptions due for renewal' do
        tenant1 = create(:tenant)
        tenant2 = create(:tenant)
        tenant3 = create(:tenant)
        plan1 = create(:plan)
        plan2 = create(:plan)
        plan3 = create(:plan)
        
        subscription1 = create(:subscription, :active, tenant: tenant1, plan: plan1, current_period_start: 1.month.ago, current_period_end: 1.day.ago)
        subscription2 = create(:subscription, :active, tenant: tenant2, plan: plan2, current_period_start: 1.month.ago, current_period_end: Time.current)
        future_subscription = create(:subscription, :active, tenant: tenant3, plan: plan3, current_period_end: 5.days.from_now)

        Sidekiq::Testing.fake! do
          ScheduledJobsWorker.new.perform('renewal_check')
          
          expect(SubscriptionRenewalWorker.jobs.size).to eq(2)
        end
      end

      it 'returns count of queued renewals' do
        tenant1 = create(:tenant)
        tenant2 = create(:tenant)
        plan1 = create(:plan)
        plan2 = create(:plan)
        
        create(:subscription, :active, tenant: tenant1, plan: plan1, current_period_start: 1.month.ago, current_period_end: 1.day.ago)
        create(:subscription, :active, tenant: tenant2, plan: plan2, current_period_start: 1.month.ago, current_period_end: Time.current)
        
        result = ScheduledJobsWorker.new.perform('renewal_check')
        
        expect(result).to eq(2)
      end

      it 'logs count of queued renewals' do
        tenant1 = create(:tenant)
        plan1 = create(:plan)
        create(:subscription, :active, tenant: tenant1, plan: plan1, current_period_start: 1.month.ago, current_period_end: 1.day.ago)
        
        expect(Rails.logger).to receive(:info).with("Queued 1 subscription renewals")
        
        ScheduledJobsWorker.new.perform('renewal_check')
      end

      it 'only processes active subscriptions' do
        create(:subscription, :canceled, tenant: tenant, plan: plan, current_period_start: 1.month.ago, current_period_end: 1.day.ago)
        create(:subscription, :expired, tenant: tenant, plan: plan, current_period_start: 1.month.ago, current_period_end: 1.day.ago)
        
        Sidekiq::Testing.fake! do
          ScheduledJobsWorker.new.perform('renewal_check')
          
          expect(SubscriptionRenewalWorker.jobs.size).to eq(0)
        end
      end
    end

    context 'with invoice_generation job type' do
      it 'queues invoice workers for subscriptions within 7 days' do
        tenant1 = create(:tenant)
        tenant2 = create(:tenant)
        tenant3 = create(:tenant)
        plan1 = create(:plan)
        plan2 = create(:plan)
        plan3 = create(:plan)
        
        subscription1 = create(:subscription, :active, tenant: tenant1, plan: plan1, 
          current_period_start: Time.current,
          current_period_end: 5.days.from_now
        )
        subscription2 = create(:subscription, :active, tenant: tenant2, plan: plan2,
          current_period_start: Time.current, 
          current_period_end: 6.days.from_now
        )
        far_future = create(:subscription, :active, tenant: tenant3, plan: plan3,
          current_period_start: Time.current,
          current_period_end: 10.days.from_now
        )

        Sidekiq::Testing.fake! do
          ScheduledJobsWorker.new.perform('invoice_generation')
          
          expect(InvoiceGenerationWorker.jobs.size).to eq(2)
        end
      end

      it 'skips subscriptions that already have invoices' do
        subscription = create(:subscription, :active, tenant: tenant, plan: plan,
          current_period_start: Time.current,
          current_period_end: 5.days.from_now
        )
        
        # Create existing invoice
        inv = create(:invoice, :open, tenant: tenant, subscription: subscription)
        create(:invoice_line_item, invoice: inv, description: 'Test', amount: 99.99, tax_rate: 0, tax_amount: 0.0)
        inv.save!

        Sidekiq::Testing.fake! do
          ScheduledJobsWorker.new.perform('invoice_generation')
          
          expect(InvoiceGenerationWorker.jobs.size).to eq(0)
        end
      end

      it 'returns count of queued invoice generations' do
        create(:subscription, :active, tenant: tenant, plan: plan,
          current_period_start: Time.current,
          current_period_end: 5.days.from_now
        )
        
        result = ScheduledJobsWorker.new.perform('invoice_generation')
        
        expect(result).to eq(1)
      end

      it 'logs count of queued invoice generations' do
        create(:subscription, :active, tenant: tenant, plan: plan,
          current_period_start: Time.current,
          current_period_end: 5.days.from_now
        )
        
        expect(Rails.logger).to receive(:info).with("Queued 1 invoice generations")
        
        ScheduledJobsWorker.new.perform('invoice_generation')
      end
    end

    context 'with payment_reminders job type' do
      it 'queues reminder workers for invoices due within 7 days' do
        invoice1 = create(:invoice, :open, tenant: tenant, due_date: 3.days.from_now)
        create(:invoice_line_item, invoice: invoice1, description: 'Test', amount: 99.99, tax_rate: 0, tax_amount: 0.0)
        invoice1.save!
        
        invoice2 = create(:invoice, :open, tenant: tenant, due_date: 6.days.from_now)
        create(:invoice_line_item, invoice: invoice2, description: 'Test', amount: 99.99, tax_rate: 0, tax_amount: 0.0)
        invoice2.save!
        
        far_future = create(:invoice, :open, tenant: tenant, due_date: 10.days.from_now)

        Sidekiq::Testing.fake! do
          ScheduledJobsWorker.new.perform('payment_reminders')
          
          expect(PaymentReminderWorker.jobs.size).to eq(2)
        end
      end

      it 'skips invoices that received reminder in last 24 hours' do
        invoice = create(:invoice, :open, tenant: tenant, due_date: 3.days.from_now)
        create(:invoice_line_item, invoice: invoice, description: 'Test', amount: 99.99, tax_rate: 0, tax_amount: 0.0)
        invoice.update!(metadata: { 'reminder_sent_at' => 12.hours.ago.iso8601 })

        Sidekiq::Testing.fake! do
          ScheduledJobsWorker.new.perform('payment_reminders')
          
          expect(PaymentReminderWorker.jobs.size).to eq(0)
        end
      end

      it 'queues reminder for invoice with old reminder' do
        invoice = create(:invoice, :open, tenant: tenant, due_date: 3.days.from_now)
        create(:invoice_line_item, invoice: invoice, description: 'Test', amount: 99.99, tax_rate: 0, tax_amount: 0.0)
        invoice.update!(metadata: { 'reminder_sent_at' => 48.hours.ago.iso8601 })

        Sidekiq::Testing.fake! do
          ScheduledJobsWorker.new.perform('payment_reminders')
          
          expect(PaymentReminderWorker.jobs.size).to eq(1)
        end
      end

      it 'skips paid invoices' do
        invoice = create(:invoice, :paid, tenant: tenant, due_date: 3.days.from_now)
        create(:invoice_line_item, invoice: invoice, description: 'Test', amount: 99.99, tax_rate: 0, tax_amount: 0.0)
        invoice.save!

        Sidekiq::Testing.fake! do
          ScheduledJobsWorker.new.perform('payment_reminders')
          
          expect(PaymentReminderWorker.jobs.size).to eq(0)
        end
      end

      it 'skips overdue invoices' do
        invoice = create(:invoice, :open, tenant: tenant, due_date: 1.day.ago)

        Sidekiq::Testing.fake! do
          ScheduledJobsWorker.new.perform('payment_reminders')
          
          expect(PaymentReminderWorker.jobs.size).to eq(0)
        end
      end

      it 'returns count of queued reminders' do
        invoice = create(:invoice, :open, tenant: tenant, due_date: 3.days.from_now)
        create(:invoice_line_item, invoice: invoice, description: 'Test', amount: 99.99, tax_rate: 0, tax_amount: 0.0)
        invoice.save!
        
        result = ScheduledJobsWorker.new.perform('payment_reminders')
        
        expect(result).to eq(1)
      end

      it 'logs count of queued reminders' do
        invoice = create(:invoice, :open, tenant: tenant, due_date: 3.days.from_now)
        create(:invoice_line_item, invoice: invoice, description: 'Test', amount: 99.99, tax_rate: 0, tax_amount: 0.0)
        invoice.save!
        
        expect(Rails.logger).to receive(:info).with("Queued 1 payment reminders")
        
        ScheduledJobsWorker.new.perform('payment_reminders')
      end
    end

    context 'with cleanup_expired job type' do
      it 'enqueues ExpiredSubscriptionCleanupWorker' do
        Sidekiq::Testing.fake! do
          expect {
            ScheduledJobsWorker.new.perform('cleanup_expired')
          }.to change(ExpiredSubscriptionCleanupWorker.jobs, :size).by(1)
        end
      end
    end

    context 'with unknown job type' do
      it 'logs error' do
        expect(Rails.logger).to receive(:error).with("Unknown scheduled job type: invalid_type")
        
        ScheduledJobsWorker.new.perform('invalid_type')
      end

      it 'does not enqueue any workers' do
        Sidekiq::Testing.fake! do
          ScheduledJobsWorker.new.perform('invalid_type')
          
          expect(SubscriptionRenewalWorker.jobs.size).to eq(0)
          expect(InvoiceGenerationWorker.jobs.size).to eq(0)
          expect(PaymentReminderWorker.jobs.size).to eq(0)
          expect(ExpiredSubscriptionCleanupWorker.jobs.size).to eq(0)
        end
      end
    end

    context 'queue configuration' do
      it 'uses default queue' do
        expect(ScheduledJobsWorker.sidekiq_options['queue']).to eq(:default)
      end

      it 'has 1 retry attempt' do
        expect(ScheduledJobsWorker.sidekiq_options['retry']).to eq(1)
      end
    end
  end
end
