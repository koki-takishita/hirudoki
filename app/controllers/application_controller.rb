class ApplicationController < ActionController::Base
  # 一覧のページ送り（pagy メソッド）を、どの Controller でも使えるようにする
  include Pagy::Method

  # ログインのあとに戻す画面として覚える URL（パスとクエリ）の長さの上限
  RETURN_TO_MAX_BYTES = 1_000

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # どの画面もログイン必須から始め、ログインなしで開ける画面だけを allow_unauthenticated_access で開ける
  # （開け忘れても「開けない」側になる）
  before_action :require_login

  helper_method :current_user

  def self.allow_unauthenticated_access(**)
    skip_before_action(:require_login, **)
  end

  private

  def current_user
    return @current_user if defined?(@current_user)

    @current_user = User.find_by(id: session[:user_id])
  end

  def require_login
    return if current_user

    # ログインのあとに戻す画面。入れるのはパスとクエリだけで、ホスト名は入れない（外のサイトへ移さない）
    # GET だけにするのは、フォームの送信（POST など）は、ログインのあとに同じ内容で送り直せないため
    # HEAD は GET と同じルートに入るので、同じに扱う
    session[:return_to] = request.fullpath if (request.get? || request.head?) && returnable_path?
    redirect_to new_session_path, alert: t("sessions.login_required")
  end

  # セッションは Cookie に入れていて、4KB を超えると例外になる。とても長い URL は覚えない（ログインのあとは献立の画面に移る）
  def returnable_path?
    request.fullpath.bytesize <= RETURN_TO_MAX_BYTES
  end

  def log_in(user)
    admin_id = session[:admin_id]
    # reset_session で消えるので、先に取り出す
    @return_to = session[:return_to]
    # ログインの前から使われていたセッションを引き継がない（セッションの乗っ取りを防ぐ）
    reset_session
    # 同じブラウザの管理者のログインは外さない
    session[:admin_id] = admin_id
    session[:user_id] = user.id
  end

  def after_login_path
    @return_to || root_path
  end
end
