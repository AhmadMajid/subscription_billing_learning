FactoryBot.define do
  factory :user do
    tenant
    sequence(:email) { |n| "user#{n}@example.com" }
    password { 'Password123!' }
    password_confirmation { 'Password123!' }
    first_name { 'John' }
    last_name { 'Doe' }
    role { 'user' }
    status { 'active' }
    preferences { {} }

    trait :admin do
      role { 'admin' }
    end

    trait :owner do
      role { 'owner' }
    end

    trait :inactive do
      status { 'inactive' }
    end

    trait :suspended do
      status { 'suspended' }
    end

    trait :with_subscriptions do
      after(:create) do |user|
        create_list(:subscription, 2, user: user, tenant: user.tenant)
      end
    end
  end
end
