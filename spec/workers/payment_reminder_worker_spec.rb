require 'rails_helper'

RSpec.describe PaymentReminderWorker, type: :worker do
  let(:tenant) { create(:tenant) }
  let(:plan) { create(:plan) }
  let(:subscription) { create(:subscription, tenant: tenant, plan: plan) }
  let(:invoice) do
    inv = create(:invoice, :open, tenant: tenant, subscription: subscription)
    create(:invoice_line_item, invoice: inv, description: 'Test', amount: 99.99, tax_rate: 0, tax_amount: 0.0)
    inv.save!
    inv.reload
    inv.update!(due_date: 5.days.from_now)
    inv
  end

  describe '#perform' do
    context 'when invoice is open and has due date' do
      it 'enqueues the job' do
        Sidekiq::Testing.fake! do
          expect {
            PaymentReminderWorker.perform_async(invoice.id)
          }.to change(PaymentReminderWorker.jobs, :size).by(1)
        end
      end

      it 'logs reminder sent' do
        Sidekiq::Testing.inline! do
          days_until_due = (invoice.due_date.to_date - Date.current).to_i
          
          expect(Rails.logger).to receive(:info).with(
            "Payment reminder sent for invoice #{invoice.id}, due in #{days_until_due} days"
          )
          
          PaymentReminderWorker.perform_async(invoice.id)
        end
      end

      it 'updates invoice metadata with reminder info' do
        Sidekiq::Testing.inline! do
          PaymentReminderWorker.perform_async(invoice.id)
          
          invoice.reload
          expect(invoice.metadata['reminder_sent_at']).to be_present
          expect(invoice.metadata['reminder_days_before_due']).to be_present
        end
      end

      it 'records correct days until due' do
        Sidekiq::Testing.inline! do
          days_until_due = (invoice.due_date.to_date - Date.current).to_i
          
          PaymentReminderWorker.new.perform(invoice.id)
          
          invoice.reload
          expect(invoice.metadata['reminder_days_before_due']).to eq(days_until_due)
        end
      end
    end

    context 'when invoice is already paid' do
      let(:paid_invoice) do
        inv = create(:invoice, :paid, tenant: tenant, subscription: subscription)
        create(:invoice_line_item, invoice: inv, description: 'Test', amount: 99.99, tax_rate: 0, tax_amount: 0.0)
        inv.save!
        inv.reload
        inv.update!(due_date: 5.days.from_now)
        inv
      end

      it 'skips sending reminder' do
        allow(Rails.logger).to receive(:info) # Allow any logger calls
        expect(Rails.logger).not_to receive(:info).with(/Payment reminder sent/)
        
        PaymentReminderWorker.new.perform(paid_invoice.id)
      end

      it 'does not update invoice metadata' do
        original_metadata = paid_invoice.metadata
        
        PaymentReminderWorker.new.perform(paid_invoice.id)
        
        paid_invoice.reload
        expect(paid_invoice.metadata).to eq(original_metadata)
      end
    end

    context 'when invoice has no due date' do
      let(:no_due_date_invoice) do
        inv = create(:invoice, :open, tenant: tenant, subscription: subscription)
        create(:invoice_line_item, invoice: inv, description: 'Test', amount: 99.99, tax_rate: 0, tax_amount: 0.0)
        inv.save!
        inv.reload
        inv.update!(due_date: nil)
        inv
      end

      it 'skips sending reminder' do
        allow(Rails.logger).to receive(:info) # Allow any logger calls
        expect(Rails.logger).not_to receive(:info).with(/Payment reminder sent/)
        
        PaymentReminderWorker.new.perform(no_due_date_invoice.id)
      end
    end

    context 'when invoice does not exist' do
      it 'logs error and does not retry' do
        expect(Rails.logger).to receive(:error).with("Invoice not found: 99999")
        
        expect {
          PaymentReminderWorker.new.perform(99999)
        }.not_to raise_error
      end
    end

    context 'queue configuration' do
      it 'uses low priority queue' do
        expect(PaymentReminderWorker.sidekiq_options['queue']).to eq(:low)
      end

      it 'has 2 retry attempts' do
        expect(PaymentReminderWorker.sidekiq_options['retry']).to eq(2)
      end
    end
  end
end
