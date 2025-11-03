class CreateSubscriptions < ActiveRecord::Migration[7.1]
  def change
    create_table :subscriptions do |t|
      t.references :tenant, null: false, foreign_key: true, index: true
      t.references :plan, null: false, foreign_key: true, index: true
      t.references :user, null: false, foreign_key: true, index: true
      t.string :status, null: false, default: 'active'
      t.datetime :current_period_start
      t.datetime :current_period_end
      t.datetime :trial_ends_at
      t.datetime :canceled_at
      t.datetime :ended_at
      t.json :metadata, default: {}

      t.timestamps
    end

    add_index :subscriptions, [:tenant_id, :status]
    add_index :subscriptions, :status
    add_index :subscriptions, :current_period_end
    add_index :subscriptions, :trial_ends_at
  end
end
