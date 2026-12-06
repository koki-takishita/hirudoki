module ApplicationHelper
  def yen(amount)
    number_to_currency(amount, unit: "¥", format: "%u%n")
  end

  # 郵便番号はハイフンなしの7桁で保存しているので、表示するときだけ「150-0041」の形にする
  def postal_code_with_hyphen(postal_code)
    "#{postal_code[0, 3]}-#{postal_code[3, 4]}"
  end

  def bento_type_name(bento_type)
    t("bento_types.#{bento_type}")
  end

  def bento_type_options
    Bento.bento_types.keys.map { |bento_type| [bento_type_name(bento_type), bento_type] }
  end

  def order_status_name(status)
    t("order_statuses.#{status}")
  end

  def order_status_options
    Order.statuses.keys.map { |status| [order_status_name(status), status] }
  end

  def served_on_options(dates)
    dates.map { |date| [l(date, format: :with_weekday), date.iso8601] }
  end

  # 5つのうち、点数の分を「★」、残りを「☆」にする。平均（4.5 など）は、四捨五入した数にする
  def rating_stars(rating)
    filled = rating.round
    ("★" * filled) + ("☆" * (5 - filled))
  end

  # 曜日の数字は Date#wday と同じ（日=0〜土=6）なので、rails-i18n の曜日の名前の並びをそのまま引ける
  def day_of_week_name(day_of_week)
    t("date.day_names")[day_of_week]
  end

  def day_of_week_abbr(day_of_week)
    t("date.abbr_day_names")[day_of_week]
  end

  # 無効な配達エリアは、利用者の選択肢に出さない
  def delivery_area_options
    DeliveryArea.where(active: true).order(:postal_code).map do |delivery_area|
      ["#{delivery_area.name}（#{postal_code_with_hyphen(delivery_area.postal_code)}）", delivery_area.id]
    end
  end

  # 非販売の弁当も日別献立に登録できるので、選択肢に入れて「非販売」と付ける
  def bento_options
    Bento.order(:position, :id).map do |bento|
      type_and_sale = bento.for_sale? ? bento_type_name(bento.bento_type) : "#{bento_type_name(bento.bento_type)}・非販売"
      ["#{bento.name}（#{type_and_sale}）", bento.id]
    end
  end
end
