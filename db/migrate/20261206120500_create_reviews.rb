class CreateReviews < ActiveRecord::Migration[8.1]
  def change
    create_table :reviews do |t|
      # 評価は注文1件につき1回だけなので、order_id のインデックスを一意にする
      t.references :order, null: false, foreign_key: true, index: { unique: true }
      t.integer :rating, null: false
      t.text :comment

      t.timestamps

      t.check_constraint "rating BETWEEN 1 AND 5", name: "reviews_rating_check"
    end
  end
end
