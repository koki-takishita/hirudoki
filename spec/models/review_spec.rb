require "rails_helper"

RSpec.describe Review do
  describe "関連" do
    it "注文に属する" do
      order = create(:order, status: "received")
      review = create(:review, order: order)

      expect(review.order).to eq order
    end
  end

  describe "評価" do
    it "1 と 5 は保存できる" do
      expect(build(:review, rating: 1)).to be_valid
      expect(build(:review, rating: 5)).to be_valid
    end

    it "0 は保存できず、「評価を選択してください」と出る" do
      review = build(:review, rating: 0)

      expect(review).not_to be_valid
      expect(review.errors.full_messages).to eq ["評価を選択してください"]
    end

    it "6 は保存できない" do
      review = build(:review, rating: 6)

      expect(review).not_to be_valid
      expect(review.errors.full_messages).to eq ["評価を選択してください"]
    end

    it "空は保存できず、「評価を選択してください」と出る" do
      review = build(:review, rating: nil)

      expect(review).not_to be_valid
      expect(review.errors.full_messages).to eq ["評価を選択してください"]
    end

    it "小数（2.5）・数字でない文字は保存できない" do
      expect(build(:review, rating: "2.5")).not_to be_valid
      expect(build(:review, rating: "五")).not_to be_valid
    end
  end

  describe "注文" do
    it "受取済の注文への1件目の評価は保存できる" do
      order = create(:order, status: "received")

      expect(build(:review, order: order)).to be_valid
    end

    it "同じ注文への2件目の評価は保存できず、「この注文は、すでに評価済みです」と出る" do
      order = create(:order, status: "received")
      create(:review, order: order)
      second = build(:review, order: order)

      expect(second).not_to be_valid
      expect(second.errors.full_messages).to eq ["この注文は、すでに評価済みです"]
    end

    it "別の注文への評価は、同じ利用者・同じ献立でも保存できる" do
      user = create(:user)
      daily_menu = create(:daily_menu)
      create(:review, order: create(:order, user: user, daily_menu: daily_menu, status: "received"))
      other_order = create(:order, user: user, daily_menu: daily_menu, status: "received")

      expect(build(:review, order: other_order)).to be_valid
    end

    it "注文済の注文への評価は保存できず、「受取済の注文だけ、評価できます」と出る" do
      review = build(:review, order: create(:order, status: "ordered"))

      expect(review).not_to be_valid
      expect(review.errors.full_messages).to eq ["受取済の注文だけ、評価できます"]
    end

    it "キャンセル済の注文への評価は保存できない" do
      review = build(:review, order: create(:order, status: "canceled"))

      expect(review).not_to be_valid
      expect(review.errors.full_messages).to eq ["受取済の注文だけ、評価できます"]
    end

    it "注文が無い評価は保存できない" do
      expect(build(:review, order: nil)).not_to be_valid
    end

    # 受取済であることは、評価を作るときだけの条件。投稿された評価は、注文のステータスが変わっても残す
    it "評価を付けたあとに注文がキャンセル済になっても、評価は残り、検証にも通る" do
      order = create(:order, status: "received")
      review = create(:review, order: order, rating: 4)
      order.update!(status: "canceled")

      expect(described_class.find(review.id)).to be_valid
      expect(described_class.find(review.id).rating).to eq 4
    end
  end

  describe "コメント" do
    it "コメントが無くても保存できる" do
      expect(build(:review, comment: nil)).to be_valid
      expect(build(:review, comment: "")).to be_valid
    end

    it "1,000文字は保存できる" do
      expect(build(:review, comment: "あ" * 1_000)).to be_valid
    end

    it "1,001文字は保存できず、「コメントは1000文字以内で入力してください」と出る" do
      review = build(:review, comment: "あ" * 1_001)

      expect(review).not_to be_valid
      expect(review.errors.full_messages).to eq ["コメントは1000文字以内で入力してください"]
    end

    it "前後の空白（半角・全角・改行）を取り除く。途中の空白と改行は変えない" do
      review = build(:review, comment: " 　\n鮭が大きくて　満足でした。\nまた頼みます。\n　 ")

      expect(review.comment).to eq "鮭が大きくて　満足でした。\nまた頼みます。"
    end

    it "前後の空白を取り除いてから数える（1,000文字の前後に空白があっても保存できる）" do
      expect(build(:review, comment: "　#{"あ" * 1_000}　")).to be_valid
    end

    # フォームから届く改行は CR＋LF（2文字）。1文字と数えないと、画面で見える 1,000文字が 1,001文字になって断られる
    it "改行（CR＋LF）は1文字と数える（499文字 ＋ 改行 ＋ 500文字は保存でき、改行は LF で保存する）" do
      review = create(:review, comment: "#{"あ" * 499}\r\n#{"い" * 500}")

      expect(review.reload.comment).to eq "#{"あ" * 499}\n#{"い" * 500}"
    end

    it "500文字 ＋ 改行（CR＋LF）＋ 500文字は、1,001文字なので保存できない" do
      expect(build(:review, comment: "#{"あ" * 500}\r\n#{"い" * 500}")).not_to be_valid
    end

    it "CR だけの改行も、LF にそろえる" do
      review = build(:review, comment: "1行目\r2行目\r\n3行目\n4行目")

      expect(review.comment).to eq "1行目\n2行目\n3行目\n4行目"
    end

    it "空白だけのコメントは、空文字として保存する" do
      review = create(:review, comment: " 　\n")

      expect(review.reload.comment).to eq ""
    end
  end

  describe "注文の行をロックして保存する（save_with_order_lock）" do
    it "受取済の注文への評価を保存し、true を返す" do
      order = create(:order, status: "received")
      review = described_class.new(order: order, rating: 4, comment: "鮭が大きくて満足でした。")

      expect(review.save_with_order_lock).to be true
      expect(order.reload.review).to have_attributes(rating: 4, comment: "鮭が大きくて満足でした。")
    end

    it "評価が空だと、保存せずに false を返し、理由が入る" do
      order = create(:order, status: "received")
      review = described_class.new(order: order, rating: nil, comment: "鮭が大きくて満足でした。")

      expect(review.save_with_order_lock).to be false
      expect(review.errors.full_messages).to eq ["評価を選択してください"]
      expect(described_class.count).to eq 0
    end

    it "評価済みの注文には、保存せずに false を返す（1件目の評価は変わらない）" do
      order = create(:order, status: "received")
      create(:review, order: order, rating: 5)
      second = described_class.new(order: order, rating: 1)

      expect(second.save_with_order_lock).to be false
      expect(described_class.where(order: order).pluck(:rating)).to eq [5]
    end

    it "注文済の注文には、保存せずに false を返す" do
      order = create(:order, status: "ordered")
      review = described_class.new(order: order, rating: 4)

      expect(review.save_with_order_lock).to be false
      expect(described_class.count).to eq 0
    end

    # 画面を開いたあとに、管理者がステータスを変えたとき。手元の注文は「受取済」のままなので、行をロックして読み直してから確かめる
    it "読み込んだあとに、別の操作でキャンセル済に変わっていた注文には、保存せずに false を返す" do
      order = create(:order, status: "received")
      Order.find(order.id).update!(status: "canceled")
      review = described_class.new(order: order, rating: 4)

      expect(review.save_with_order_lock).to be false
      expect(described_class.count).to eq 0
    end

    # 2つのタブで評価の投稿を開き、両方から送ったとき
    it "読み込んだあとに、別の操作で評価が付いていた注文には、例外にならず、保存せずに false を返す" do
      order = create(:order, status: "received")
      # 手元の注文に「評価は無い」と読み込ませてから、別の操作で評価を付ける
      order.review
      create(:review, order: Order.find(order.id), rating: 5)
      second = described_class.new(order: order, rating: 1)

      expect(second.save_with_order_lock).to be false
      expect(second.errors.full_messages).to eq ["この注文は、すでに評価済みです"]
      expect(described_class.where(order: order).pluck(:rating)).to eq [5]
    end

    it "注文の行だけをロックする" do
      review = described_class.new(order: create(:order, status: "received"), rating: 4)
      sqls = []
      record_sql = ->(*, payload) { sqls << payload[:sql] }

      ActiveSupport::Notifications.subscribed(record_sql, "sql.active_record") do
        review.save_with_order_lock
      end

      expect(sqls.grep(/FOR UPDATE/).map { |sql| sql[/FROM "(\w+)"/, 1] }).to eq %w[orders]
    end
  end

  # モデルの検証があっても DB の制約を確かめられるように、検証を通さずに保存する（save!(validate: false)）
  describe "DB の制約" do
    it "同じ注文への2件目の評価は保存できない" do
      order = create(:order, status: "received")
      create(:review, order: order)
      duplicate = build(:review, order: order)

      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "評価が 1 なら保存できる" do
      review = build(:review, rating: 1)

      review.save!(validate: false)

      expect(review.reload.rating).to eq 1
    end

    it "評価が 0 だと保存できない" do
      review = build(:review, rating: 0)

      expect { review.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "評価が 6 だと保存できない" do
      review = build(:review, rating: 6)

      expect { review.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end
end
