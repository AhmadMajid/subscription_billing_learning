class CreatePayments < ActiveRecord::Migration[7.1]
  def change
    create_table :payments do |t|
      t.bigint :tenant_id, null: false
      t.bigint :invoice_id, null: false
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.string :payment_method, null: false
      t.string :status, default: 'pending', null: false
      t.string :transaction_id
      t.datetime :payment_date
      t.jsonb :metadata, default: {}, null: false
      t.text :notes

      t.timestamps
    end
    add_index :payments, :tenant_id
    add_index :payments, :invoice_id
    add_index :payments, :status
    add_index :payments, :payment_date
    add_index :payments, :transaction_id
    
    add_foreign_key :payments, :tenants
    add_foreign_key :payments, :invoices
  end
end
