class CreateUsers < ActiveRecord::Migration[7.1]
  def change
    create_table :users do |t|
      t.references :tenant, null: false, foreign_key: true, index: true
      t.string :email, null: false
      t.string :password_digest, null: false
      t.string :first_name
      t.string :last_name
      t.string :role, default: 'user'
      t.string :status, default: 'active'
      t.datetime :last_login_at
      t.text :preferences

      t.timestamps
    end

    add_index :users, [:tenant_id, :email], unique: true
    add_index :users, :email
    add_index :users, :status
    add_index :users, :role
  end
end
