require 'rails_helper'

RSpec.describe SubscriptionRenewalWorker, type: :worker do
  let(:tenant) { create(:tenant) }
  let(:plan) { create(:plan, price: 99.99, billing_interval: 'monthly') }
  let(:subscription) { create(:subscription, :active, tenant: tenant, plan: plan) }

  describe '#perform' do
    context 'when subscription exists and is renewable' do
      it 'enqueues the job' do
        Sidekiq::Testing.fake! do
          expect {
            SubscriptionRenewalWorker.perform_async(subscription.id)
          }.to change(SubscriptionRenewalWorker.jobs, :size).by(1)
        end
      end

      it 'renews the subscription successfully' do
        Sidekiq::Testing.inline! do
          original_period_end = subscription.current_period_end
          
          SubscriptionRenewalWorker.perform_async(subscription.id)
          
          subscription.reload
          expect(subscription.current_period_end).to be > original_period_end
        end
      end

      it 'logs success message' do
        Sidekiq::Testing.inline! do
          expect(Rails.logger).to receive(:info).with("Successfully renewed subscription #{subscription.id}")
          
          SubscriptionRenewalWorker.new.perform(subscription.id)
        end
      end

      it 'uses SubscriptionService to renew' do
        service = instance_double(SubscriptionService)
        allow(SubscriptionService).to receive(:new).with(tenant).and_return(service)
        expect(service).to receive(:renew_subscription).with(subscription).and_return({ success: true })
        
        SubscriptionRenewalWorker.new.perform(subscription.id)
      end
    end

    context 'when renewal fails' do
      it 'logs error and raises exception' do
        service = instance_double(SubscriptionService)
        allow(SubscriptionService).to receive(:new).with(tenant).and_return(service)
        allow(service).to receive(:renew_subscription).and_return({ success: false, error: 'Renewal failed' })
        
        expect(Rails.logger).to receive(:error).with("Failed to renew subscription #{subscription.id}: Renewal failed")
        
        expect {
          SubscriptionRenewalWorker.new.perform(subscription.id)
        }.to raise_error(RuntimeError, 'Subscription renewal failed: Renewal failed')
      end

      it 'retries on failure' do
        Sidekiq::Testing.fake! do
          allow_any_instance_of(SubscriptionRenewalWorker).to receive(:perform).and_raise(StandardError)
          
          expect(SubscriptionRenewalWorker.sidekiq_options['retry']).to eq(3)
        end
      end
    end

    context 'when subscription does not exist' do
      it 'logs error and does not retry' do
        expect(Rails.logger).to receive(:error).with("Subscription not found: 99999")
        
        expect {
          SubscriptionRenewalWorker.new.perform(99999)
        }.not_to raise_error
      end

      it 'does not create any database records' do
        expect {
          SubscriptionRenewalWorker.new.perform(99999)
        }.not_to change { Subscription.count }
      end
    end

    context 'queue configuration' do
      it 'uses critical queue' do
        expect(SubscriptionRenewalWorker.sidekiq_options['queue']).to eq(:critical)
      end

      it 'has 3 retry attempts' do
        expect(SubscriptionRenewalWorker.sidekiq_options['retry']).to eq(3)
      end
    end
  end
end
