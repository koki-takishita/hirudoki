class CreateOrders < ActiveRecord::Migration[8.1]
  def change
    create_table :orders do |t|
      t.references :user, null: false, foreign_key: true
      t.references :daily_menu, null: false, foreign_key: true
      t.integer :quantity, null: false
      t.references :delivery_area, null: false, foreign_key: true
      t.string :delivery_address, null: false
      t.integer :unit_price, null: false
      t.integer :unit_discount, null: false
      t.integer :total_price, null: false
      t.string :status, null: false, default: "ordered"
      # 値があれば定期注文由来、NULL なら手動注文
      t.references :subscription, null: true, foreign_key: true

      t.timestamps

      t.check_constraint "quantity BETWEEN 1 AND 3", name: "orders_quantity_check"
      t.check_constraint "status::text IN ('ordered', 'received', 'canceled')", name: "orders_status_check"
    end
  end
end
