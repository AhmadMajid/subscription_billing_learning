# frozen_string_literal: true

class AddPerformanceIndexes < ActiveRecord::Migration[7.1]
  def change
    # Users table indexes
    add_index :users, :tenant_id unless index_exists?(:users, :tenant_id)
    add_index :users, :email unless index_exists?(:users, :email)
    add_index :users, [:tenant_id, :email], unique: true unless index_exists?(:users, [:tenant_id, :email])
    add_index :users, :role unless index_exists?(:users, :role)
    
    # Plans table indexes
    add_index :plans, :tenant_id unless index_exists?(:plans, :tenant_id)
    add_index :plans, :active unless index_exists?(:plans, :active)
    add_index :plans, [:tenant_id, :active] unless index_exists?(:plans, [:tenant_id, :active])
    
    # Subscriptions table indexes
    add_index :subscriptions, :tenant_id unless index_exists?(:subscriptions, :tenant_id)
    add_index :subscriptions, :user_id unless index_exists?(:subscriptions, :user_id)
    add_index :subscriptions, :plan_id unless index_exists?(:subscriptions, :plan_id)
    add_index :subscriptions, :status unless index_exists?(:subscriptions, :status)
    add_index :subscriptions, :current_period_start unless index_exists?(:subscriptions, :current_period_start)
    add_index :subscriptions, :current_period_end unless index_exists?(:subscriptions, :current_period_end)
    add_index :subscriptions, [:tenant_id, :status] unless index_exists?(:subscriptions, [:tenant_id, :status])
    add_index :subscriptions, [:user_id, :status] unless index_exists?(:subscriptions, [:user_id, :status])
    add_index :subscriptions, [:current_period_end, :status] unless index_exists?(:subscriptions, [:current_period_end, :status])
    
    # Invoices table indexes
    add_index :invoices, :tenant_id unless index_exists?(:invoices, :tenant_id)
    add_index :invoices, :subscription_id unless index_exists?(:invoices, :subscription_id)
    add_index :invoices, :status unless index_exists?(:invoices, :status)
    add_index :invoices, :due_date unless index_exists?(:invoices, :due_date)
    add_index :invoices, :created_at unless index_exists?(:invoices, :created_at)
    add_index :invoices, [:tenant_id, :status] unless index_exists?(:invoices, [:tenant_id, :status])
    add_index :invoices, [:subscription_id, :status] unless index_exists?(:invoices, [:subscription_id, :status])
    add_index :invoices, [:due_date, :status] unless index_exists?(:invoices, [:due_date, :status])
    
    # Invoice line items indexes
    add_index :invoice_line_items, :invoice_id unless index_exists?(:invoice_line_items, :invoice_id)
    add_index :invoice_line_items, :subscription_id unless index_exists?(:invoice_line_items, :subscription_id)
    
    # Payments table indexes
    add_index :payments, :tenant_id unless index_exists?(:payments, :tenant_id)
    add_index :payments, :invoice_id unless index_exists?(:payments, :invoice_id)
    add_index :payments, :status unless index_exists?(:payments, :status)
    add_index :payments, :payment_date unless index_exists?(:payments, :payment_date)
    add_index :payments, [:tenant_id, :status] unless index_exists?(:payments, [:tenant_id, :status])
    add_index :payments, [:invoice_id, :status] unless index_exists?(:payments, [:invoice_id, :status])
    add_index :payments, [:payment_date, :status] unless index_exists?(:payments, [:payment_date, :status])
    
    # Tenants table indexes
    add_index :tenants, :subdomain, unique: true unless index_exists?(:tenants, :subdomain)
    add_index :tenants, :created_at unless index_exists?(:tenants, :created_at)
  end
end