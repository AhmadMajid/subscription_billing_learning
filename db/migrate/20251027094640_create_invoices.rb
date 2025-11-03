class CreateInvoices < ActiveRecord::Migration[7.1]
  def change
    create_table :invoices do |t|
      t.bigint :tenant_id, null: false
      t.bigint :subscription_id
      t.string :invoice_number, null: false
      t.decimal :amount, precision: 10, scale: 2, default: 0.0, null: false
      t.decimal :tax_amount, precision: 10, scale: 2, default: 0.0, null: false
      t.decimal :total_amount, precision: 10, scale: 2, default: 0.0, null: false
      t.string :status, default: 'draft', null: false
      t.datetime :due_date
      t.datetime :paid_at
      t.text :description
      t.jsonb :metadata, default: {}, null: false

      t.timestamps
    end
    add_index :invoices, :tenant_id
    add_index :invoices, :subscription_id
    add_index :invoices, :invoice_number, unique: true
    add_index :invoices, :status
    add_index :invoices, :due_date
    
    add_foreign_key :invoices, :tenants
    add_foreign_key :invoices, :subscriptions
  end
end
