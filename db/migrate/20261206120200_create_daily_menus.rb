class CreateDailyMenus < ActiveRecord::Migration[8.1]
  def change
    create_table :daily_menus do |t|
      t.date :served_on, null: false
      t.references :bento, null: false, foreign_key: true
      t.integer :capacity, null: false

      t.timestamps

      t.check_constraint "capacity >= 0", name: "daily_menus_capacity_check"
    end

    add_index :daily_menus, %i[served_on bento_id], unique: true
  end
end
