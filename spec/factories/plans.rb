FactoryBot.define do
  factory :plan do
    sequence(:name) { |n| "Plan #{n}" }
    description { 'A great subscription plan' }
    price { 29.99 }
    billing_interval { 'monthly' }
    features { { 'feature1' => true, 'feature2' => 'unlimited' } }
    user_limit { 10 }
    storage_limit_gb { 100 }
    active { true }
    sort_order { 1 }

    trait :free do
      name { 'Free Plan' }
      price { 0 }
      user_limit { 1 }
      storage_limit_gb { 5 }
      sort_order { 0 }
    end

    trait :basic do
      name { 'Basic Plan' }
      price { 9.99 }
      user_limit { 5 }
      storage_limit_gb { 50 }
      sort_order { 1 }
    end

    trait :pro do
      name { 'Pro Plan' }
      price { 29.99 }
      user_limit { 25 }
      storage_limit_gb { 500 }
      sort_order { 2 }
    end

    trait :enterprise do
      name { 'Enterprise Plan' }
      price { 99.99 }
      user_limit { nil }
      storage_limit_gb { nil }
      sort_order { 3 }
    end

    trait :yearly do
      billing_interval { 'yearly' }
      price { 299.99 }
    end

    trait :inactive do
      active { false }
    end
  end
end
