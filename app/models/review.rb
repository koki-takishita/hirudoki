class Review < ApplicationRecord
  # 選べる評価（課題の 1-4、4章）
  RATINGS = (1..5)
  # コメントは text のカラムで、DB には上限が無い。際限なく長い文が保存されないように、上限を決める
  COMMENT_MAX_LENGTH = 1_000

  belongs_to :order

  # フォームから届く改行は CR＋LF（2文字）。LF（1文字）にそろえないと、画面で見える文字数より多く数えて、上限で断ってしまう
  # 前後の空白も取り除く。strip は全角の空白を取り除かないので、[[:space:]] で探す。コメントの途中の空白と改行は残す
  normalizes :comment, with: lambda { |comment|
    comment.gsub(/\r\n?/, "\n").gsub(/\A[[:space:]]+|[[:space:]]+\z/, "")
  }

  validates :rating, numericality: { only_integer: true, in: RATINGS, message: :inclusion }
  validates :comment, length: { maximum: COMMENT_MAX_LENGTH }
  # 評価は、注文1件につき1回だけ（課題の 1-4、4章）
  validates :order, uniqueness: true
  # 受取済であることは、作るときだけ確かめる。どの保存でも確かめる形にすると、
  # 評価を付けたあとにステータスが変わった注文の評価が、検証に通らなくなる
  validate :order_must_be_received, on: :create

  # 保存したら true、条件に合わなければ保存せずに false を返す（理由は errors に入る）
  # 注文は必ず入っている前提（注文の無い評価で呼ぶと、with_lock で例外になる）
  def save_with_order_lock
    # 検証の前に、注文の行をロックして読み直す。ロックしないと、同じ注文への2つの投稿が、どちらも「評価はまだ無い」と
    # 判定して保存に進み、あとの保存が DB の一意の index で例外になる
    # 管理者が同時にステータスを変えることもあるので、いまのステータスで確かめる
    order.with_lock do
      save
    end
  end

  private

  # 注文の無い評価を valid?・save で確かめたときは、belongs_to の必須の検証が理由を出すので、ここでは何もしない
  def order_must_be_received
    return if order.nil? || order.received?

    errors.add(:order, :not_received)
  end
end
