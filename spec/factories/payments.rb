FactoryBot.define do
  factory :payment do
    association :tenant
    association :invoice
    
    amount { 99.99 }
    payment_method { 'manual' }
    status { 'pending' }
    payment_date { nil }
    transaction_id { nil }
    notes { nil }
    metadata { {} }

    trait :completed do
      status { 'completed' }
      payment_date { Time.current }
      transaction_id { "TXN-#{SecureRandom.hex(8)}" }
    end

    trait :failed do
      status { 'failed' }
      notes { 'Payment failed due to insufficient funds' }
    end

    trait :refunded do
      status { 'refunded' }
      payment_date { 1.day.ago }
      transaction_id { "TXN-#{SecureRandom.hex(8)}" }
    end

    trait :credit_card do
      payment_method { 'credit_card' }
      transaction_id { "CC-#{SecureRandom.hex(8)}" }
    end

    trait :bank_transfer do
      payment_method { 'bank_transfer' }
      transaction_id { "BT-#{SecureRandom.hex(8)}" }
    end
  end
end
