module ApplicationHelper
  def yen(amount)
    number_to_currency(amount, unit: "¥", format: "%u%n")
  end

  def bento_type_name(bento_type)
    t("bento_types.#{bento_type}")
  end

  def bento_type_options
    Bento.bento_types.keys.map { |bento_type| [bento_type_name(bento_type), bento_type] }
  end
end
