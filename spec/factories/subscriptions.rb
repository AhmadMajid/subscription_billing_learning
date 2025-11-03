FactoryBot.define do
  factory :subscription do
    tenant
    plan
    user { association :user, tenant: tenant }
    status { 'trial' }
    metadata { {} }

    trait :active do
      status { 'active' }
    end

    trait :canceled do
      status { 'canceled' }
      canceled_at { 1.day.ago }
    end

    trait :suspended do
      status { 'suspended' }
    end

    trait :expired do
      status { 'expired' }
      current_period_start { 2.months.ago }
      current_period_end { 1.week.ago }
    end

    trait :monthly do
      after(:build) do |subscription|
        subscription.plan ||= create(:plan, :basic, billing_interval: 'monthly')
      end
    end

    trait :yearly do
      after(:build) do |subscription|
        subscription.plan ||= create(:plan, :pro, :yearly)
      end
    end

    trait :expiring_soon do
      current_period_start { Time.current }
      current_period_end { 3.days.from_now }
    end
  end
end
