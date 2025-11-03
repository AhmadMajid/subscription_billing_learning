FactoryBot.define do
  factory :invoice do
    association :tenant
    association :subscription
    
    sequence(:invoice_number) { |n| "INV-#{Time.current.strftime('%Y%m%d')}-#{n.to_s.rjust(4, '0')}" }
    amount { 99.99 }
    tax_amount { 9.99 }
    total_amount { 109.98 }
    status { 'draft' }
    due_date { 30.days.from_now }
    description { 'Monthly subscription' }
    metadata { {} }

    trait :open do
      status { 'open' }
    end

    trait :paid do
      status { 'paid' }
      paid_at { Time.current }
    end

    trait :void do
      status { 'void' }
    end

    trait :overdue do
      status { 'open' }
      due_date { 7.days.ago }
    end
  end
end
