class CreateSubscriptions < ActiveRecord::Migration[8.1]
  def change
    create_table :subscriptions do |t|
      # user_id のインデックスは、下の一意のインデックス（user_id が先頭）が兼ねる
      t.references :user, null: false, foreign_key: true, index: false
      t.integer :day_of_week, null: false
      t.string :bento_type, null: false
      t.integer :quantity, null: false
      t.references :delivery_area, null: false, foreign_key: true
      t.string :delivery_address, null: false
      t.boolean :active, null: false, default: true

      t.timestamps

      t.check_constraint "day_of_week BETWEEN 1 AND 5", name: "subscriptions_day_of_week_check"
      t.check_constraint "bento_type::text IN ('japanese', 'western', 'chinese', 'healthy')",
                         name: "subscriptions_bento_type_check"
      t.check_constraint "quantity BETWEEN 1 AND 3", name: "subscriptions_quantity_check"
    end

    add_index :subscriptions, %i[user_id day_of_week], unique: true
  end
end
