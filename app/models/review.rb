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
  # 同じ瞬間に2つの投稿が来ると、どちらもこの検証を通ることがある。そのときは DB の一意の index が2件目を止める（例外になる）
  # まれなので、注文の行のロックまではしていない
  validates :order, uniqueness: true
  # 受取済であることは、作るときだけ確かめる。どの保存でも確かめる形にすると、
  # 評価を付けたあとにステータスが変わった注文の評価が、検証に通らなくなる
  validate :order_must_be_received, on: :create

  private

  # 注文の無い評価は、belongs_to の必須の検証が理由を出すので、ここでは何もしない
  def order_must_be_received
    return if order.nil? || order.received?

    errors.add(:order, :not_received)
  end
end
