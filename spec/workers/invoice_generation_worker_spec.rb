require 'rails_helper'

RSpec.describe InvoiceGenerationWorker, type: :worker do
  let(:tenant) { create(:tenant) }
  let(:plan) { create(:plan, price: 99.99) }
  let(:subscription) { create(:subscription, :active, tenant: tenant, plan: plan) }

  describe '#perform' do
    context 'when subscription exists' do
      it 'enqueues the job' do
        Sidekiq::Testing.fake! do
          expect {
            InvoiceGenerationWorker.perform_async(subscription.id)
          }.to change(InvoiceGenerationWorker.jobs, :size).by(1)
        end
      end

      it 'generates an invoice successfully' do
        Sidekiq::Testing.inline! do
          expect {
            InvoiceGenerationWorker.perform_async(subscription.id)
          }.to change { Invoice.count }.by(1)
        end
      end

      it 'logs success message with invoice id' do
        service = instance_double(InvoiceService)
        invoice = create(:invoice, tenant: tenant, subscription: subscription)
        
        allow(InvoiceService).to receive(:new).with(tenant).and_return(service)
        allow(service).to receive(:create_invoice_for_subscription).and_return({ 
          success: true, 
          invoice: invoice 
        })
        
        expect(Rails.logger).to receive(:info).with(
          "Successfully generated invoice #{invoice.id} for subscription #{subscription.id}"
        )
        
        InvoiceGenerationWorker.new.perform(subscription.id)
      end

      it 'uses InvoiceService to create invoice' do
        service = instance_double(InvoiceService)
        allow(InvoiceService).to receive(:new).with(tenant).and_return(service)
        
        expect(service).to receive(:create_invoice_for_subscription)
          .with(subscription)
          .and_return({ success: true, invoice: create(:invoice, tenant: tenant) })
        
        InvoiceGenerationWorker.new.perform(subscription.id)
      end
    end

    context 'when invoice generation fails' do
      it 'logs error and raises exception' do
        service = instance_double(InvoiceService)
        allow(InvoiceService).to receive(:new).with(tenant).and_return(service)
        allow(service).to receive(:create_invoice_for_subscription).and_return({ 
          success: false, 
          error: 'Invoice creation failed' 
        })
        
        expect(Rails.logger).to receive(:error).with(
          "Failed to generate invoice for subscription #{subscription.id}: Invoice creation failed"
        )
        
        expect {
          InvoiceGenerationWorker.new.perform(subscription.id)
        }.to raise_error(RuntimeError, 'Invoice generation failed: Invoice creation failed')
      end

      it 'retries on failure' do
        expect(InvoiceGenerationWorker.sidekiq_options['retry']).to eq(3)
      end
    end

    context 'when subscription does not exist' do
      it 'logs error and does not retry' do
        expect(Rails.logger).to receive(:error).with("Subscription not found: 99999")
        
        expect {
          InvoiceGenerationWorker.new.perform(99999)
        }.not_to raise_error
      end

      it 'does not create any invoices' do
        expect {
          InvoiceGenerationWorker.new.perform(99999)
        }.not_to change { Invoice.count }
      end
    end

    context 'queue configuration' do
      it 'uses default queue' do
        expect(InvoiceGenerationWorker.sidekiq_options['queue']).to eq(:default)
      end

      it 'has 3 retry attempts' do
        expect(InvoiceGenerationWorker.sidekiq_options['retry']).to eq(3)
      end
    end
  end
end
