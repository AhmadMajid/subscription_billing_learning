class CreateInvoiceLineItems < ActiveRecord::Migration[7.1]
  def change
    create_table :invoice_line_items do |t|
      t.bigint :invoice_id, null: false
      t.string :description, null: false
      t.decimal :quantity, precision: 10, scale: 2, default: 1.0, null: false
      t.decimal :unit_price, precision: 10, scale: 2, default: 0.0, null: false
      t.decimal :amount, precision: 10, scale: 2, default: 0.0, null: false
      t.decimal :tax_rate, precision: 5, scale: 2, default: 0.0, null: false
      t.decimal :tax_amount, precision: 10, scale: 2, default: 0.0, null: false
      t.decimal :total, precision: 10, scale: 2, default: 0.0, null: false
      t.jsonb :metadata, default: {}, null: false

      t.timestamps
    end
    add_index :invoice_line_items, :invoice_id
    
    add_foreign_key :invoice_line_items, :invoices
  end
end
