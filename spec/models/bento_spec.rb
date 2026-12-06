require "rails_helper"

RSpec.describe Bento do
  describe "必須の項目" do
    it "弁当名・弁当タイプ・価格・表示順があれば保存できる（説明は空でもよい）" do
      bento = build(:bento, name: "鮭の塩焼き弁当", description: "", bento_type: "japanese", price: 600, position: 10)

      expect(bento).to be_valid
    end

    it "弁当名が空だと保存できない" do
      bento = build(:bento, name: "")

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["弁当名を入力してください"]
    end

    it "価格が空だと保存できない" do
      bento = build(:bento, price: "")

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["価格を入力してください"]
    end

    it "表示順が空だと保存できない" do
      bento = build(:bento, position: "")

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["表示順を入力してください"]
    end
  end

  describe "弁当名" do
    it "50文字は保存でき、51文字は保存できない" do
      longest = build(:bento, name: "あ" * 50)
      too_long = build(:bento, name: "あ" * 51)

      expect(longest).to be_valid
      expect(too_long).not_to be_valid
      expect(too_long.errors.full_messages).to eq ["弁当名は50文字以内で入力してください"]
    end
  end

  describe "説明" do
    it "500文字は保存でき、501文字は保存できない" do
      longest = build(:bento, description: "あ" * 500)
      too_long = build(:bento, description: "あ" * 501)

      expect(longest).to be_valid
      expect(too_long).not_to be_valid
      expect(too_long.errors.full_messages).to eq ["説明は500文字以内で入力してください"]
    end
  end

  describe "弁当タイプ" do
    it "和食・洋食・中華・ヘルシーは保存できる" do
      bentos = %w[japanese western chinese healthy].map { |bento_type| build(:bento, bento_type:) }

      expect(bentos).to all(be_valid)
    end

    it "4つ以外の値は保存できない" do
      bento = build(:bento, bento_type: "korean")

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["弁当タイプを選択してください"]
    end

    it "空だと保存できない" do
      bento = build(:bento, bento_type: "")

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["弁当タイプを選択してください"]
    end

    it "献立のある弁当のタイプを変えて、同じ提供日に同じ弁当タイプの献立が2件になる変更は保存できない" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western")
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))
      create(:daily_menu, bento: hamburg, served_on: Date.new(2026, 12, 8))

      hamburg.bento_type = "japanese"

      expect(hamburg).not_to be_valid
      expect(hamburg.errors.full_messages).to eq ["弁当タイプは、同じ提供日に同じ弁当タイプの献立があるため変更できません"]
    end

    it "献立のある弁当のタイプを、同じ提供日に献立が無い弁当タイプに変える変更は保存できる" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western")
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))
      create(:daily_menu, bento: hamburg, served_on: Date.new(2026, 12, 8))
      # 別の提供日（12/9）の中華の献立は、12/8 の重なりに数えない
      create(:daily_menu, bento: create(:bento, name: "油淋鶏弁当", bento_type: "chinese"), served_on: Date.new(2026, 12, 9))

      hamburg.bento_type = "chinese"

      expect(hamburg).to be_valid
    end

    it "同じ提供日に同じ弁当タイプの献立が2件あっても、弁当タイプを変えない編集（弁当名・価格）は保存できる" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      teriyaki = create(:bento, name: "鶏の照り焼き弁当", bento_type: "japanese")
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))
      # 検証が入る前に作られた重なりを、検証を通さずに作る
      build(:daily_menu, bento: teriyaki, served_on: Date.new(2026, 12, 8)).save!(validate: false)

      teriyaki.name = "鶏の照り焼き弁当（大盛り）"
      teriyaki.price = 650

      expect(teriyaki).to be_valid
    end
  end

  describe "価格" do
    it "0円と99,999円は保存できる" do
      free = build(:bento, price: 0)
      highest = build(:bento, price: 99_999)

      expect(free).to be_valid
      expect(highest).to be_valid
    end

    it "マイナスは保存できない" do
      bento = build(:bento, price: -1)

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["価格は0以上の値にしてください"]
    end

    it "100,000円は保存できない" do
      bento = build(:bento, price: 100_000)

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["価格は99999以下の値にしてください"]
    end

    it "小数は保存できない" do
      bento = build(:bento, price: "600.5")

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["価格は整数で入力してください"]
    end

    it "数字でない文字は保存できない" do
      bento = build(:bento, price: "六百円")

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["価格は数値で入力してください"]
    end
  end

  describe "表示順" do
    it "0と9,999は保存できる" do
      first = build(:bento, position: 0)
      last = build(:bento, position: 9_999)

      expect(first).to be_valid
      expect(last).to be_valid
    end

    it "マイナスは保存できない" do
      bento = build(:bento, position: -1)

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["表示順は0以上の値にしてください"]
    end

    it "10,000は保存できない" do
      bento = build(:bento, position: 10_000)

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["表示順は9999以下の値にしてください"]
    end

    it "小数は保存できない" do
      bento = build(:bento, position: "1.5")

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["表示順は整数で入力してください"]
    end

    it "ほかの弁当と同じ数字でも保存できる" do
      create(:bento, position: 10)
      bento = build(:bento, position: 10)

      expect(bento).to be_valid
    end
  end

  describe "販売フラグ" do
    it "指定しなければ販売中になる" do
      bento = create(:bento)

      expect(bento.for_sale).to be true
    end

    it "空だと保存できない" do
      bento = build(:bento, for_sale: nil)

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["販売を選択してください"]
    end
  end

  describe "画像" do
    it "画像が無くても保存できる" do
      bento = build(:bento)

      expect(bento).to be_valid
    end

    it "JPEG の画像を保存できる" do
      bento = build(:bento)
      bento.image.attach(io: file_fixture("bento.jpg").open, filename: "bento.jpg")

      expect(bento).to be_valid
    end

    it "PNG の画像を保存できる" do
      bento = build(:bento)
      bento.image.attach(io: file_fixture("bento.png").open, filename: "bento.png")

      expect(bento).to be_valid
    end

    it "WebP の画像を保存できる" do
      bento = build(:bento)
      bento.image.attach(io: file_fixture("bento.webp").open, filename: "bento.webp")

      expect(bento).to be_valid
    end

    it "画像でないファイル（PDF）は保存できない" do
      bento = build(:bento)
      bento.image.attach(io: file_fixture("menu.pdf").open, filename: "menu.pdf")

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["画像は JPEG・PNG・WebP のファイルを選んでください"]
    end

    it "名前と種類を画像に見せかけた PDF も、中身を見て保存しない" do
      bento = build(:bento)
      bento.image.attach(io: file_fixture("menu.pdf").open, filename: "menu.jpg", content_type: "image/jpeg")

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["画像は JPEG・PNG・WebP のファイルを選んでください"]
    end

    it "15MB ちょうど（15,728,640 バイト）の画像は保存できる" do
      bento = build(:bento)
      bento.image.attach(io: StringIO.new("a" * 15_728_640), filename: "big.jpg", content_type: "image/jpeg")

      expect(bento).to be_valid
    end

    it "15MB を1バイトでも超える画像は保存できない" do
      bento = build(:bento)
      bento.image.attach(io: StringIO.new("a" * 15_728_641), filename: "big.jpg", content_type: "image/jpeg")

      expect(bento).not_to be_valid
      expect(bento.errors.full_messages).to eq ["画像は 15MB 以下のファイルを選んでください"]
    end

    it "JPEG の画像を、一覧と編集の画面に出す大きさ（192×144）に縮小できる" do
      bento = create(:bento)
      bento.image.attach(io: file_fixture("bento.jpg").open, filename: "bento.jpg")

      thumb = Vips::Image.new_from_buffer(bento.image.variant(:thumb).processed.download, "")

      expect([thumb.width, thumb.height]).to eq [192, 144]
    end

    it "PNG の画像を、192×144 に縮小できる" do
      bento = create(:bento)
      bento.image.attach(io: file_fixture("bento.png").open, filename: "bento.png")

      thumb = Vips::Image.new_from_buffer(bento.image.variant(:thumb).processed.download, "")

      expect([thumb.width, thumb.height]).to eq [192, 144]
    end

    it "WebP の画像を、192×144 に縮小できる" do
      bento = create(:bento)
      bento.image.attach(io: file_fixture("bento.webp").open, filename: "bento.webp")

      thumb = Vips::Image.new_from_buffer(bento.image.variant(:thumb).processed.download, "")

      expect([thumb.width, thumb.height]).to eq [192, 144]
    end
  end

  describe "平均評価" do
    it "同じ弁当の別の提供日の注文に付いた 5 と 4 は、4.5（弁当ごとに集める）" do
      bento = create(:bento)
      monday_menu = create(:daily_menu, bento: bento, served_on: Date.new(2026, 12, 7))
      tuesday_menu = create(:daily_menu, bento: bento, served_on: Date.new(2026, 12, 8))
      create(:review, rating: 5, order: create(:order, daily_menu: monday_menu, status: "received"))
      create(:review, rating: 4, order: create(:order, daily_menu: tuesday_menu, status: "received"))

      expect(bento.average_rating).to eq 4.5
    end

    it "ほかの弁当の評価は数えない" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western")
      salmon_menu = create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 7))
      hamburg_menu = create(:daily_menu, bento: hamburg, served_on: Date.new(2026, 12, 7))
      create(:review, rating: 3, order: create(:order, daily_menu: salmon_menu, status: "received"))
      create(:review, rating: 1, order: create(:order, daily_menu: hamburg_menu, status: "received"))

      expect(salmon.average_rating).to eq 3
    end

    it "評価が無ければ nil" do
      bento = create(:bento)
      create(:order, daily_menu: create(:daily_menu, bento: bento), status: "received")

      expect(bento.average_rating).to be_nil
    end

    it "小数第2位を四捨五入する（4, 4, 4, 5 の平均 4.25 は 4.3）" do
      menu = create(:daily_menu)
      [4, 4, 4, 5].each do |rating|
        create(:review, rating:, order: create(:order, daily_menu: menu, status: "received"))
      end

      expect(menu.bento.average_rating).to eq 4.3
    end

    it "評価を付けたあとにキャンセル済みになった注文の評価も、平均に入れる（投稿された評価は消さない）" do
      menu = create(:daily_menu)
      create(:review, rating: 5, order: create(:order, daily_menu: menu, status: "received"))
      canceled_order = create(:order, daily_menu: menu, status: "received")
      create(:review, rating: 1, order: canceled_order)
      canceled_order.update!(status: "canceled")

      expect(menu.bento.average_rating).to eq 3
    end
  end

  describe "削除" do
    it "日別献立から参照されている弁当は削除できない" do
      bento = create(:bento)
      create(:daily_menu, bento: bento)

      expect(bento.destroy).to be false
      expect(described_class.exists?(bento.id)).to be true
    end

    it "削除できないときは、理由と代わりの手段が入る" do
      bento = create(:bento)
      create(:daily_menu, bento: bento)

      bento.destroy

      expect(bento.errors.full_messages).to eq ["この弁当の日別献立があるため、削除できません。販売をやめる場合は、「販売しない」に切り替えてください"]
    end

    it "注文がある弁当は削除できない（キャンセル済みの注文も数える）" do
      bento = create(:bento)
      daily_menu = create(:daily_menu, bento: bento)
      create(:order, daily_menu: daily_menu, status: "canceled")

      expect(bento.destroy).to be false
      expect(described_class.exists?(bento.id)).to be true
    end

    it "削除できなかった弁当の画像は残る" do
      bento = create(:bento)
      bento.image.attach(io: file_fixture("bento.jpg").open, filename: "bento.jpg")
      create(:daily_menu, bento: bento)

      expect { bento.destroy }.not_to have_enqueued_job(ActiveStorage::PurgeJob)
      expect(bento.reload.image).to be_attached
    end

    it "削除できた弁当の画像は、消す Job が積まれる" do
      bento = create(:bento)
      bento.image.attach(io: file_fixture("bento.jpg").open, filename: "bento.jpg")

      expect { bento.destroy }.to have_enqueued_job(ActiveStorage::PurgeJob)
    end

    it "日別献立が無い弁当は削除できる" do
      bento = create(:bento)

      bento.destroy

      expect(described_class.exists?(bento.id)).to be false
    end
  end

  describe "税込の価格（price_with_tax）" do
    it "価格 600円の弁当は、消費税 48円を足して 648円" do
      bento = build(:bento, price: 600)

      expect(bento.price_with_tax).to eq 648
    end

    it "価格 333円の弁当は、消費税 26.64円を切り捨てた 26円を足して 359円" do
      bento = build(:bento, price: 333)

      expect(bento.price_with_tax).to eq 359
    end
  end
end
