FactoryBot.define do
  factory :tenant do
    sequence(:name) { |n| "Company #{n}" }
    sequence(:slug) { |n| "company-#{n}" }
    status { 'active' }
    settings { {} }

    trait :inactive do
      status { 'inactive' }
    end

    trait :suspended do
      status { 'suspended' }
    end

    trait :with_users do
      after(:create) do |tenant|
        create_list(:user, 3, tenant: tenant)
      end
    end

    trait :with_subscription do
      after(:create) do |tenant|
        plan = create(:plan)
        user = create(:user, tenant: tenant)
        create(:subscription, tenant: tenant, plan: plan, user: user)
      end
    end
  end
end
