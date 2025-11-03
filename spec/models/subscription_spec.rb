require 'rails_helper'

RSpec.describe Subscription, type: :model do
  describe 'associations' do
    it { should belong_to(:tenant) }
    it { should belong_to(:plan) }
    it { should belong_to(:user) }
  end

  describe 'validations' do
    subject { build(:subscription) }

    it { should validate_presence_of(:tenant_id) }
    it { should validate_presence_of(:plan_id) }
    it { should validate_presence_of(:user_id) }
    # Note: current_period_end is set by callback, so we don't validate presence directly
    it { should validate_inclusion_of(:status).in_array(%w[active canceled suspended expired trial]) }

    describe 'period_end_after_start' do
      it 'is invalid when period end is before start' do
        subscription = build(:subscription,
          current_period_start: Time.current,
          current_period_end: 1.day.ago
        )
        expect(subscription).not_to be_valid
        expect(subscription.errors[:current_period_end]).to include('must be after period start')
      end

      it 'is valid when period end is after start' do
        subscription = build(:subscription,
          current_period_start: Time.current,
          current_period_end: 1.month.from_now
        )
        subscription.valid?
        expect(subscription.errors[:current_period_end]).to be_empty
      end
    end

    describe 'one_active_subscription_per_tenant' do
      it 'allows only one active subscription per tenant' do
        tenant = create(:tenant)
        plan = create(:plan)
        user = create(:user, tenant: tenant)
        create(:subscription, :active, tenant: tenant, plan: plan, user: user)

        duplicate = build(:subscription, :active, tenant: tenant, plan: plan, user: user)
        expect(duplicate).not_to be_valid
        expect(duplicate.errors[:base]).to include('Tenant already has an active subscription')
      end

      it 'allows multiple canceled subscriptions' do
        tenant = create(:tenant)
        plan = create(:plan)
        user = create(:user, tenant: tenant)
        create(:subscription, :canceled, tenant: tenant, plan: plan, user: user)

        another = build(:subscription, :canceled, tenant: tenant, plan: plan, user: user)
        expect(another).to be_valid
      end
    end
  end

  describe 'callbacks' do
    describe 'before_validation on create' do
      it 'sets initial period if not present' do
        subscription = build(:subscription, current_period_start: nil, current_period_end: nil)
        subscription.valid?
        
        expect(subscription.current_period_start).to be_present
        expect(subscription.current_period_end).to be_present
      end

      it 'sets default status to trial' do
        subscription = build(:subscription, status: nil)
        subscription.valid?
        
        expect(subscription.status).to eq('trial')
      end
    end
  end

  describe 'scopes' do
    let(:tenant) { create(:tenant) }
    let!(:active_sub) { create(:subscription, :active, tenant: tenant) }
    let!(:canceled_sub) { create(:subscription, :canceled, tenant: tenant) }
    let!(:suspended_sub) { create(:subscription, :suspended, tenant: tenant) }
    let!(:expired_sub) { create(:subscription, :expired, tenant: tenant) }
    let!(:trial_sub) { create(:subscription, tenant: create(:tenant)) }

    describe '.active' do
      it 'returns only active subscriptions' do
        expect(Subscription.active).to include(active_sub)
        expect(Subscription.active).not_to include(canceled_sub, suspended_sub, expired_sub)
      end
    end

    describe '.canceled' do
      it 'returns only canceled subscriptions' do
        expect(Subscription.canceled).to contain_exactly(canceled_sub)
      end
    end

    describe '.suspended' do
      it 'returns only suspended subscriptions' do
        expect(Subscription.suspended).to contain_exactly(suspended_sub)
      end
    end

    describe '.expired' do
      it 'returns only expired subscriptions' do
        expect(Subscription.expired).to contain_exactly(expired_sub)
      end
    end

    describe '.trial' do
      it 'returns only trial subscriptions' do
        expect(Subscription.trial).to include(trial_sub)
      end
    end

    describe '.for_tenant' do
      it 'returns subscriptions for specific tenant' do
        other_tenant = create(:tenant)
        other_sub = create(:subscription, tenant: other_tenant)

        expect(Subscription.for_tenant(tenant.id)).to include(active_sub)
        expect(Subscription.for_tenant(tenant.id)).not_to include(other_sub)
      end
    end

    describe '.expiring_soon' do
      let!(:expiring_sub) { create(:subscription, :expiring_soon, tenant: tenant) }

      it 'returns subscriptions expiring within specified days' do
        expect(Subscription.expiring_soon(7)).to include(expiring_sub)
        expect(Subscription.expiring_soon(7)).not_to include(active_sub)
      end
    end
  end

  describe 'instance methods' do
    describe 'status checks' do
      it '#active? returns true for active status' do
        sub = build(:subscription, :active)
        expect(sub.active?).to be true
      end

      it '#canceled? returns true for canceled status' do
        sub = build(:subscription, :canceled)
        expect(sub.canceled?).to be true
      end

      it '#suspended? returns true for suspended status' do
        sub = build(:subscription, :suspended)
        expect(sub.suspended?).to be true
      end

      it '#expired? returns true for expired status' do
        sub = build(:subscription, :expired)
        expect(sub.expired?).to be true
      end

      it '#trial? returns true for trial status' do
        sub = build(:subscription)
        expect(sub.trial?).to be true
      end
    end

    describe 'status transitions' do
      let(:subscription) { create(:subscription) }

      describe '#activate!' do
        it 'updates status to active' do
          subscription.activate!
          expect(subscription.reload.status).to eq('active')
        end
      end

      describe '#cancel!' do
        it 'updates status to canceled and sets canceled_at' do
          subscription.cancel!
          expect(subscription.reload.status).to eq('canceled')
          expect(subscription.canceled_at).to be_present
        end
      end

      describe '#suspend!' do
        it 'updates status to suspended' do
          subscription.suspend!
          expect(subscription.reload.status).to eq('suspended')
        end
      end

      describe '#expire!' do
        it 'updates status to expired' do
          subscription.expire!
          expect(subscription.reload.status).to eq('expired')
        end
      end
    end

    describe '#renew!' do
      let(:subscription) { create(:subscription, :monthly) }

      it 'extends the subscription period' do
        old_end = subscription.current_period_end
        subscription.renew!

        expect(subscription.reload.current_period_start).to eq(old_end)
        expect(subscription.current_period_end).to be > old_end
      end

      it 'sets status to active' do
        subscription.update(status: 'expired')
        subscription.renew!

        expect(subscription.reload.status).to eq('active')
      end

      it 'accepts custom period end date' do
        custom_end = 2.months.from_now
        subscription.renew!(custom_end)

        expect(subscription.reload.current_period_end).to be_within(1.second).of(custom_end)
      end
    end

    describe '#change_plan!' do
      let(:subscription) { create(:subscription) }
      let(:new_plan) { create(:plan, :pro) }

      it 'updates the plan' do
        subscription.change_plan!(new_plan)
        expect(subscription.reload.plan).to eq(new_plan)
      end
    end

    describe '#days_remaining' do
      it 'returns days until period end for active subscription' do
        subscription = create(:subscription, 
          current_period_start: Time.current,
          current_period_end: 5.days.from_now
        )
        expect(subscription.days_remaining).to eq(5)
      end

      it 'returns 0 for expired subscription' do
        subscription = create(:subscription, :expired)
        expect(subscription.days_remaining).to eq(0)
      end

      it 'returns 0 for canceled subscription' do
        subscription = create(:subscription, :canceled)
        expect(subscription.days_remaining).to eq(0)
      end
    end

    describe '#expired_period?' do
      it 'returns true when current period has passed' do
        subscription = create(:subscription, 
          current_period_start: 2.months.ago,
          current_period_end: 1.day.ago
        )
        expect(subscription.expired_period?).to be true
      end

      it 'returns false when period is still active' do
        subscription = create(:subscription, current_period_end: 1.day.from_now)
        expect(subscription.expired_period?).to be false
      end
    end
  end

  describe 'billing interval handling' do
    it 'calculates correct end date for monthly plan' do
      plan = create(:plan, billing_interval: 'monthly')
      subscription = create(:subscription, plan: plan)

      expected_end = subscription.current_period_start + 1.month
      expect(subscription.current_period_end).to be_within(1.second).of(expected_end)
    end

    it 'calculates correct end date for yearly plan' do
      plan = create(:plan, billing_interval: 'yearly')
      subscription = create(:subscription, plan: plan)

      expected_end = subscription.current_period_start + 1.year
      expect(subscription.current_period_end).to be_within(1.second).of(expected_end)
    end
  end
end
