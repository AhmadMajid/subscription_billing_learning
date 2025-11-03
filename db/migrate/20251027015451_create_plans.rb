class CreatePlans < ActiveRecord::Migration[7.1]
  def change
    create_table :plans do |t|
      t.string :name, null: false
      t.text :description
      t.decimal :price, precision: 10, scale: 2, null: false
      t.string :billing_interval, null: false # monthly, yearly, etc.
      t.json :features, default: {}
      t.integer :user_limit
      t.integer :storage_limit_gb
      t.boolean :active, default: true
      t.integer :sort_order, default: 0

      t.timestamps
    end

    add_index :plans, :name, unique: true
    add_index :plans, :active
    add_index :plans, :billing_interval
    add_index :plans, :sort_order
  end
end
