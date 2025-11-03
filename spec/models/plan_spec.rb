require 'rails_helper'

RSpec.describe Plan, type: :model do
  describe 'associations' do
    it { should have_many(:subscriptions).dependent(:restrict_with_error) }
  end

  describe 'validations' do
    subject { build(:plan) }

    it { should validate_presence_of(:name) }
    it { should validate_uniqueness_of(:name) }
    it { should validate_length_of(:name).is_at_least(2).is_at_most(100) }
    it { should validate_presence_of(:price) }
    it { should validate_numericality_of(:price).is_greater_than_or_equal_to(0) }
    it { should validate_presence_of(:billing_interval) }
    it { should validate_inclusion_of(:billing_interval).in_array(%w[monthly yearly]) }
    it { should validate_numericality_of(:user_limit).is_greater_than(0).only_integer.allow_nil }
    it { should validate_numericality_of(:storage_limit_gb).is_greater_than(0).only_integer.allow_nil }
  end

  describe 'scopes' do
    let!(:active_plan) { create(:plan, active: true) }
    let!(:inactive_plan) { create(:plan, active: false) }
    let!(:monthly_plan) { create(:plan, billing_interval: 'monthly') }
    let!(:yearly_plan) { create(:plan, :yearly) }

    describe '.active' do
      it 'returns only active plans' do
        expect(Plan.active).to include(active_plan)
        expect(Plan.active).not_to include(inactive_plan)
      end
    end

    describe '.inactive' do
      it 'returns only inactive plans' do
        expect(Plan.inactive).to contain_exactly(inactive_plan)
      end
    end

    describe '.monthly' do
      it 'returns only monthly plans' do
        expect(Plan.monthly).to include(monthly_plan)
        expect(Plan.monthly).not_to include(yearly_plan)
      end
    end

    describe '.yearly' do
      it 'returns only yearly plans' do
        expect(Plan.yearly).to include(yearly_plan)
        expect(Plan.yearly).not_to include(monthly_plan)
      end
    end

    describe '.ordered' do
      it 'orders by sort_order then price' do
        plan1 = create(:plan, sort_order: 2, price: 10)
        plan2 = create(:plan, sort_order: 1, price: 20)
        plan3 = create(:plan, sort_order: 1, price: 15)

        expect(Plan.where(id: [plan1.id, plan2.id, plan3.id]).ordered.to_a).to eq([plan3, plan2, plan1])
      end
    end
  end

  describe 'instance methods' do
    describe '#monthly_price' do
      it 'returns price for monthly plans' do
        plan = build(:plan, billing_interval: 'monthly', price: 29.99)
        expect(plan.monthly_price).to eq(29.99)
      end

      it 'calculates monthly price for yearly plans' do
        plan = build(:plan, :yearly, price: 299.88)
        expect(plan.monthly_price).to eq(24.99)
      end
    end

    describe '#yearly_price' do
      it 'returns price for yearly plans' do
        plan = build(:plan, :yearly, price: 299.99)
        expect(plan.yearly_price).to eq(299.99)
      end

      it 'calculates yearly price for monthly plans' do
        plan = build(:plan, billing_interval: 'monthly', price: 29.99)
        expect(plan.yearly_price).to eq(359.88)
      end
    end

    describe '#free?' do
      it 'returns true for zero price' do
        plan = build(:plan, :free)
        expect(plan.free?).to be true
      end

      it 'returns false for non-zero price' do
        plan = build(:plan, price: 29.99)
        expect(plan.free?).to be false
      end
    end

    describe '#activate!' do
      it 'sets active to true' do
        plan = create(:plan, :inactive)
        plan.activate!
        expect(plan.reload.active).to be true
      end
    end

    describe '#deactivate!' do
      it 'sets active to false' do
        plan = create(:plan, active: true)
        plan.deactivate!
        expect(plan.reload.active).to be false
      end
    end

    describe '#has_feature?' do
      it 'returns true when feature exists' do
        plan = build(:plan, features: { 'api_access' => true })
        expect(plan.has_feature?('api_access')).to be true
      end

      it 'returns false when feature does not exist' do
        plan = build(:plan, features: {})
        expect(plan.has_feature?('api_access')).to be false
      end
    end

    describe '#feature_value' do
      it 'returns feature value when it exists' do
        plan = build(:plan, features: { 'max_users' => 10 })
        expect(plan.feature_value('max_users')).to eq(10)
      end

      it 'returns nil when feature does not exist' do
        plan = build(:plan, features: {})
        expect(plan.feature_value('max_users')).to be_nil
      end
    end

    describe '#allows_users?' do
      it 'returns true when under user limit' do
        plan = build(:plan, user_limit: 10)
        expect(plan.allows_users?(5)).to be true
      end

      it 'returns false when over user limit' do
        plan = build(:plan, user_limit: 10)
        expect(plan.allows_users?(15)).to be false
      end

      it 'returns true when user_limit is nil (unlimited)' do
        plan = build(:plan, :enterprise)
        expect(plan.allows_users?(1000)).to be true
      end
    end

    describe '#allows_storage?' do
      it 'returns true when under storage limit' do
        plan = build(:plan, storage_limit_gb: 100)
        expect(plan.allows_storage?(50)).to be true
      end

      it 'returns false when over storage limit' do
        plan = build(:plan, storage_limit_gb: 100)
        expect(plan.allows_storage?(150)).to be false
      end

      it 'returns true when storage_limit_gb is nil (unlimited)' do
        plan = build(:plan, :enterprise)
        expect(plan.allows_storage?(10000)).to be true
      end
    end
  end

  describe 'callbacks' do
    describe 'before_validation on create' do
      it 'sets default sort_order to 0' do
        plan = build(:plan, sort_order: nil)
        plan.valid?
        expect(plan.sort_order).to eq(0)
      end

      it 'sets default features to empty hash' do
        plan = build(:plan, features: nil)
        plan.valid?
        expect(plan.features).to eq({})
      end
    end
  end
end
