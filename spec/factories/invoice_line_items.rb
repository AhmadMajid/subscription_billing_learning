FactoryBot.define do
  factory :invoice_line_item do
    association :invoice
    
    description { 'Subscription - Basic Plan' }
    quantity { 1.0 }
    unit_price { 99.99 }
    amount { 99.99 }
    tax_rate { 10.0 }
    tax_amount { 9.99 }
    total { 109.98 }
    metadata { {} }
  end
end
