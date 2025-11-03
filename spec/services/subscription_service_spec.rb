require 'rails_helper'

RSpec.describe SubscriptionService do
  let(:tenant) { create(:tenant) }
  let(:user) { create(:user, :admin, tenant: tenant) }
  let(:basic_plan) { create(:plan, name: 'Basic', price: 10.00, billing_interval: 'monthly') }
  let(:pro_plan) { create(:plan, name: 'Pro', price: 30.00, billing_interval: 'monthly') }
  let(:service) { described_class.new(tenant) }

  describe '#create_subscription' do
    it 'creates a new subscription with active status' do
      result = service.create_subscription(
        plan: basic_plan,
        user: user
      )

      expect(result[:success]).to be true
      subscription = result[:subscription]
      expect(subscription.status).to eq('active')
      expect(subscription.plan).to eq(basic_plan)
      expect(subscription.tenant).to eq(tenant)
    end

    it 'sets current_period_start to now' do
      freeze_time do
        result = service.create_subscription(plan: basic_plan, user: user)
        
        subscription = result[:subscription]
        expect(subscription.current_period_start.to_i).to eq(Time.current.to_i)
      end
    end

    it 'sets current_period_end based on billing interval' do
      freeze_time do
        result = service.create_subscription(plan: basic_plan, user: user)
        
        subscription = result[:subscription]
        expected_end = 1.month.from_now
        expect(subscription.current_period_end.to_date).to eq(expected_end.to_date)
      end
    end

    it 'cancels existing active subscriptions for the tenant' do
      existing = create(:subscription, tenant: tenant, status: 'active')
      
      service.create_subscription(plan: basic_plan, user: user)
      
      expect(existing.reload.status).to eq('canceled')
      expect(existing.canceled_at).to be_present
    end

    it 'does not cancel subscriptions from other tenants' do
      other_tenant = create(:tenant)
      other_subscription = create(:subscription, tenant: other_tenant, status: 'active')
      
      service.create_subscription(plan: basic_plan, user: user)
      
      expect(other_subscription.reload.status).to eq('active')
    end

    context 'with trial period' do
      it 'sets trial_ends_at when provided' do
        freeze_time do
          trial_end = 14.days.from_now
          result = service.create_subscription(
            plan: basic_plan,
            user: user,
            trial_ends_at: trial_end
          )

          subscription = result[:subscription]
          expect(subscription.trial_ends_at.to_date).to eq(trial_end.to_date)
          expect(subscription.status).to eq('trial')
        end
      end

      it 'sets status to trial when trial_ends_at is present' do
        result = service.create_subscription(
          plan: basic_plan,
          user: user,
          trial_ends_at: 7.days.from_now
        )

        expect(result[:subscription].status).to eq('trial')
      end
    end

    context 'with inactive plan' do
      it 'returns error for inactive plan' do
        inactive_plan = create(:plan, active: false)
        
        result = service.create_subscription(plan: inactive_plan, user: user)
        
        expect(result[:success]).to be false
        expect(result[:error]).to include('inactive')
      end
    end
  end

  describe '#upgrade_subscription' do
    let(:subscription) { create(:subscription, tenant: tenant, plan: basic_plan, status: 'active') }

    it 'upgrades to a higher-priced plan' do
      freeze_time do
        result = service.upgrade_subscription(subscription, pro_plan)

        expect(result[:success]).to be true
        expect(subscription.reload.plan).to eq(pro_plan)
      end
    end

    it 'extends the current period when upgrading' do
      freeze_time do
        subscription.update(
          current_period_start: Time.current,
          current_period_end: 1.month.from_now
        )

        result = service.upgrade_subscription(subscription, pro_plan)

        expect(subscription.reload.current_period_end.to_date).to eq(1.month.from_now.to_date)
      end
    end

    it 'calculates proration for upgrade' do
      freeze_time do
        # Set subscription to be 15 days into a 30-day cycle
        subscription.update(
          current_period_start: 15.days.ago,
          current_period_end: 15.days.from_now
        )

        result = service.upgrade_subscription(subscription, pro_plan)

        # Proration: (30 - 10) * (15 / 30) = ~10 dollars for remaining 15 days
        expect(result[:proration_amount]).to be_within(1.0).of(10.00)
      end
    end

    it 'returns error for inactive plan' do
      inactive_plan = create(:plan, active: false)
      
      result = service.upgrade_subscription(subscription, inactive_plan)
      
      expect(result[:success]).to be false
      expect(result[:error]).to include('inactive')
    end

    it 'returns error when subscription is not active' do
      subscription.update(status: 'canceled')
      
      result = service.upgrade_subscription(subscription, pro_plan)
      
      expect(result[:success]).to be false
      expect(result[:error]).to include('must be active')
    end
  end

  describe '#downgrade_subscription' do
    let(:subscription) { create(:subscription, tenant: tenant, plan: pro_plan, status: 'active') }

    it 'schedules downgrade to occur at end of current period' do
      result = service.downgrade_subscription(subscription, basic_plan)

      expect(result[:success]).to be true
      expect(subscription.reload.plan).to eq(pro_plan) # Still on current plan
      expect(subscription.metadata['scheduled_plan_id']).to eq(basic_plan.id)
    end

    it 'applies downgrade immediately if requested' do
      result = service.downgrade_subscription(subscription, basic_plan, immediate: true)

      expect(result[:success]).to be true
      expect(subscription.reload.plan).to eq(basic_plan)
    end

    it 'returns error for inactive plan' do
      inactive_plan = create(:plan, active: false)
      
      result = service.downgrade_subscription(subscription, inactive_plan)
      
      expect(result[:success]).to be false
    end
  end

  describe '#cancel_subscription' do
    let(:subscription) { create(:subscription, tenant: tenant, plan: basic_plan, status: 'active') }

    it 'cancels subscription immediately' do
      freeze_time do
        result = service.cancel_subscription(subscription, immediate: true)

        expect(result[:success]).to be true
        expect(subscription.reload.status).to eq('canceled')
        expect(subscription.canceled_at.to_i).to eq(Time.current.to_i)
      end
    end

    it 'schedules cancellation at end of period' do
      freeze_time do
        subscription.update(current_period_end: 10.days.from_now)
        
        result = service.cancel_subscription(subscription, immediate: false)

        expect(result[:success]).to be true
        expect(subscription.reload.status).to eq('active')
        expect(subscription.metadata['cancel_at_period_end']).to be true
      end
    end

    it 'returns error when subscription is already canceled' do
      subscription.update(status: 'canceled')
      
      result = service.cancel_subscription(subscription)
      
      expect(result[:success]).to be false
      expect(result[:error]).to include('already canceled')
    end
  end

  describe '#reactivate_subscription' do
    let(:subscription) do
      create(:subscription, 
        tenant: tenant, 
        plan: basic_plan, 
        status: 'canceled',
        canceled_at: 5.days.ago
      )
    end

    it 'reactivates a canceled subscription' do
      freeze_time do
        result = service.reactivate_subscription(subscription)

        expect(result[:success]).to be true
        expect(subscription.reload.status).to eq('active')
        expect(subscription.canceled_at).to be_nil
      end
    end

    it 'extends the billing period' do
      freeze_time do
        result = service.reactivate_subscription(subscription)

        subscription.reload
        expected_end = 1.month.from_now
        expect(subscription.current_period_end.to_date).to eq(expected_end.to_date)
      end
    end

    it 'returns error when subscription is not canceled' do
      subscription.update(status: 'active')
      
      result = service.reactivate_subscription(subscription)
      
      expect(result[:success]).to be false
      expect(result[:error]).to include('not canceled')
    end

    it 'returns error when plan is inactive' do
      subscription.plan.update(active: false)
      
      result = service.reactivate_subscription(subscription)
      
      expect(result[:success]).to be false
      expect(result[:error]).to include('inactive')
    end
  end

  describe '#renew_subscription' do
    let(:subscription) do
      create(:subscription,
        tenant: tenant,
        plan: basic_plan,
        status: 'active',
        current_period_start: 1.month.ago,
        current_period_end: Time.current
      )
    end

    it 'extends the subscription period' do
      freeze_time do
        result = service.renew_subscription(subscription)

        expect(result[:success]).to be true
        subscription.reload
        expect(subscription.current_period_start.to_i).to eq(Time.current.to_i)
        expect(subscription.current_period_end.to_date).to eq(1.month.from_now.to_date)
      end
    end

    it 'applies scheduled plan changes' do
      subscription.update(metadata: { scheduled_plan_id: pro_plan.id })
      
      result = service.renew_subscription(subscription)

      expect(subscription.reload.plan).to eq(pro_plan)
      expect(subscription.metadata['scheduled_plan_id']).to be_nil
    end

    it 'returns error when subscription is not active' do
      subscription.update(status: 'canceled')
      
      result = service.renew_subscription(subscription)
      
      expect(result[:success]).to be false
    end

    it 'returns error when plan is inactive' do
      subscription.plan.update(active: false)
      
      result = service.renew_subscription(subscription)
      
      expect(result[:success]).to be false
      expect(result[:error]).to include('inactive')
    end
  end

  describe '#suspend_subscription' do
    let(:subscription) { create(:subscription, tenant: tenant, plan: basic_plan, status: 'active') }

    it 'suspends an active subscription' do
      freeze_time do
        result = service.suspend_subscription(subscription, reason: 'Payment failed')

        expect(result[:success]).to be true
        expect(subscription.reload.status).to eq('suspended')
        expect(subscription.metadata['suspension_reason']).to eq('Payment failed')
      end
    end

    it 'stores suspension timestamp' do
      freeze_time do
        service.suspend_subscription(subscription)

        expect(subscription.reload.metadata['suspended_at']).to eq(Time.current.iso8601)
      end
    end
  end

  describe '#resume_subscription' do
    let(:subscription) do
      create(:subscription,
        tenant: tenant,
        plan: basic_plan,
        status: 'suspended',
        metadata: { suspended_at: 2.days.ago.iso8601 }
      )
    end

    it 'resumes a suspended subscription' do
      result = service.resume_subscription(subscription)

      expect(result[:success]).to be true
      expect(subscription.reload.status).to eq('active')
      expect(subscription.metadata['suspended_at']).to be_nil
    end

    it 'returns error when subscription is not suspended' do
      subscription.update(status: 'active')
      
      result = service.resume_subscription(subscription)
      
      expect(result[:success]).to be false
      expect(result[:error]).to include('not suspended')
    end
  end
end
