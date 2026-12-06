# 定期注文の生成の1回分（課題の 2-4・3-3）。管理者が指定した対象日について、定期注文設定から注文を作る
# 結果（生成した件数とスキップした設定）は保存しない。テーブルは無い
class SubscriptionOrderGeneration
  include ActiveModel::Model
  include ActiveModel::Attributes

  # スキップした設定1件。reason は Subscription#skip_reason_on が返す理由
  Skip = Data.define(:user_name, :reason)

  # 日付として読めない値（空・「2026-02-30」など）は nil になり、必須の検証が理由を出す
  attribute :target_date, :date

  attr_reader :generated_count, :skips

  validates :target_date, presence: true
  validate :target_date_must_be_orderable

  def initialize(...)
    super
    @generated_count = 0
    @skips = []
  end

  # 対象日を指定できないときは、何も生成せずに false を返す（理由は errors に入る）
  def generate(at:)
    @generated_at = at
    target_date_accepted = valid?
    # 土曜・日曜も指定できるが、何も生成されない（課題の 3-3）。土曜・日曜の設定は、検証と DB の制約で保存できないため
    generate_orders if target_date_accepted
    target_date_accepted
  end

  def weekend?
    target_date.present? && (target_date.saturday? || target_date.sunday?)
  end

  private

  # 当日〜14日先。当日は 10:00 を過ぎたら指定できない。境目は、利用者の注文と同じ DailyMenu.orderable_dates で決める
  def target_date_must_be_orderable
    return if target_date.nil?

    orderable_dates = DailyMenu.orderable_dates(@generated_at)
    return if orderable_dates.cover?(target_date)

    if target_date == @generated_at.in_time_zone.to_date
      errors.add(:target_date, :deadline_passed)
    else
      errors.add(:target_date, :out_of_range, days: DailyMenu::ORDERABLE_DAYS_AHEAD)
    end
  end

  def generate_orders
    # 設定は1件ずつ読む。利用者・配達エリアをまとめて読み込んでも、どれを使うかはスキップの理由で変わり、
    # 利用者の行はロックのために1件ずつ読み直すことになる
    Subscription.to_generate_on(target_date).order(:id).ids.each do |subscription_id|
      subscription = Subscription.find(subscription_id)
      reason = generate_from(subscription)

      if reason
        @skips << Skip.new(user_name: subscription.user.name, reason: reason)
      else
        @generated_count += 1
      end
    end
  end

  # 設定1件ごとにトランザクションを分ける。1件が例外になっても、それまでに生成した注文は残る
  # （もう一度実行すれば、生成済みはスキップされ、残りが生成される）
  # 生成したら nil、スキップしたら理由を返す
  def generate_from(subscription)
    Subscription.transaction do
      # 判定の前に、利用者の行をロックする。取らないと、判定してから保存するまでの間に、同じ利用者の手動注文や
      # 別の生成が入り、合計3個を超えたり、二重に生成したりする。残数は見ないので、日別献立の行はロックしない
      subscription.user.lock!
      daily_menu = subscription.daily_menu_on(target_date)
      reason = subscription.skip_reason_on(target_date, daily_menu)
      Order.build_from_subscription(subscription, daily_menu).save! if reason.nil?
      reason
    end
  end
end
