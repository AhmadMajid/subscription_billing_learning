require 'rails_helper'

RSpec.describe ExpiredSubscriptionCleanupWorker, type: :worker do
  let(:tenant) { create(:tenant) }
  let(:plan) { create(:plan) }

  describe '#perform' do
    context 'when there are expired active subscriptions' do
      let!(:expired_subscription) do
        tenant1 = create(:tenant)
        plan1 = create(:plan)
        create(:subscription, :active, 
          tenant: tenant1, 
          plan: plan1,
          current_period_start: 1.month.ago,
          current_period_end: 5.days.ago
        )
      end

      let!(:active_subscription) do
        tenant2 = create(:tenant)
        plan2 = create(:plan)
        create(:subscription, :active,
          tenant: tenant2,
          plan: plan2,
          current_period_end: 10.days.from_now
        )
      end

      it 'enqueues the job' do
        Sidekiq::Testing.fake! do
          expect {
            ExpiredSubscriptionCleanupWorker.perform_async
          }.to change(ExpiredSubscriptionCleanupWorker.jobs, :size).by(1)
        end
      end

      it 'marks expired subscriptions as expired' do
        ExpiredSubscriptionCleanupWorker.new.perform
        
        expect(expired_subscription.reload.status).to eq('expired')
      end

      it 'does not change active subscriptions within period' do
        ExpiredSubscriptionCleanupWorker.new.perform
        
        expect(active_subscription.reload.status).to eq('active')
      end

      it 'returns count of expired subscriptions' do
        result = ExpiredSubscriptionCleanupWorker.new.perform
        
        expect(result[:expired_active]).to eq(1)
        expect(result[:expired_trial]).to eq(0)
        expect(result[:total]).to eq(1)
      end

      it 'logs each expired subscription' do
        expect(Rails.logger).to receive(:info).with("Marked subscription #{expired_subscription.id} as expired")
        expect(Rails.logger).to receive(:info).with(/Cleanup complete/)
        
        ExpiredSubscriptionCleanupWorker.new.perform
      end
    end

    context 'when there are expired trial subscriptions' do
      let!(:expired_trial) do
        tenant1 = create(:tenant)
        plan1 = create(:plan)
        create(:subscription,
          tenant: tenant1,
          plan: plan1,
          status: 'trial',
          trial_ends_at: 3.days.ago,
          current_period_end: 10.days.from_now
        )
      end

      let!(:active_trial) do
        tenant2 = create(:tenant)
        plan2 = create(:plan)
        create(:subscription,
          tenant: tenant2,
          plan: plan2,
          status: 'trial',
          trial_ends_at: 10.days.from_now,
          current_period_end: 20.days.from_now
        )
      end

      it 'marks expired trial subscriptions as expired' do
        Sidekiq::Testing.inline! do
          ExpiredSubscriptionCleanupWorker.perform_async
          
          expect(expired_trial.reload.status).to eq('expired')
        end
      end

      it 'does not change active trials' do
        Sidekiq::Testing.inline! do
          ExpiredSubscriptionCleanupWorker.perform_async
          
          expect(active_trial.reload.status).to eq('trial')
        end
      end

      it 'returns count of expired trials' do
        result = ExpiredSubscriptionCleanupWorker.new.perform
        
        expect(result[:expired_trial]).to eq(1)
        expect(result[:expired_active]).to eq(0)
        expect(result[:total]).to eq(1)
      end

      it 'logs expired trial subscription' do
        expect(Rails.logger).to receive(:info).with("Marked trial subscription #{expired_trial.id} as expired")
        expect(Rails.logger).to receive(:info).with(/Cleanup complete/)
        
        ExpiredSubscriptionCleanupWorker.new.perform
      end
    end

    context 'when there are both expired active and trial subscriptions' do
      let!(:expired_active) do
        tenant1 = create(:tenant)
        plan1 = create(:plan)
        create(:subscription, :active,
          tenant: tenant1,
          plan: plan1,
          current_period_start: 1.month.ago,
          current_period_end: 5.days.ago
        )
      end

      let!(:expired_trial) do
        tenant2 = create(:tenant)
        plan2 = create(:plan)
        create(:subscription,
          tenant: tenant2,
          plan: plan2,
          status: 'trial',
          trial_ends_at: 3.days.ago
        )
      end

      it 'marks both as expired' do
        ExpiredSubscriptionCleanupWorker.new.perform
        
        expect(expired_active.reload.status).to eq('expired')
        expect(expired_trial.reload.status).to eq('expired')
      end

      it 'returns correct counts' do
        result = ExpiredSubscriptionCleanupWorker.new.perform
        
        expect(result[:expired_active]).to eq(1)
        expect(result[:expired_trial]).to eq(1)
        expect(result[:total]).to eq(2)
      end

      it 'logs summary' do
        allow(Rails.logger).to receive(:info) # Allow all log calls
        expect(Rails.logger).to receive(:info).with(
          "Cleanup complete: 1 active subscriptions expired, 1 trial subscriptions expired"
        )
        
        ExpiredSubscriptionCleanupWorker.new.perform
      end
    end

    context 'when there are no expired subscriptions' do
      let!(:active_subscription) do
        tenant1 = create(:tenant)
        plan1 = create(:plan)
        create(:subscription, :active,
          tenant: tenant1,
          plan: plan1,
          current_period_end: 10.days.from_now
        )
      end

      it 'returns zero counts' do
        result = ExpiredSubscriptionCleanupWorker.new.perform
        
        expect(result[:expired_active]).to eq(0)
        expect(result[:expired_trial]).to eq(0)
        expect(result[:total]).to eq(0)
      end

      it 'logs zero cleanup' do
        expect(Rails.logger).to receive(:info).with(
          "Cleanup complete: 0 active subscriptions expired, 0 trial subscriptions expired"
        )
        
        ExpiredSubscriptionCleanupWorker.new.perform
      end
    end

    context 'queue configuration' do
      it 'uses low priority queue' do
        expect(ExpiredSubscriptionCleanupWorker.sidekiq_options['queue']).to eq(:low)
      end

      it 'has 2 retry attempts' do
        expect(ExpiredSubscriptionCleanupWorker.sidekiq_options['retry']).to eq(2)
      end
    end
  end
end
