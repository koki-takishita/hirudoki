import { Controller } from "@hotwired/stimulus"

// パスワードの入力欄を、目のボタンで「見える・隠す」に切り替える
export default class extends Controller {
  static targets = ["input", "button"]

  toggle() {
    const visible = this.inputTarget.type === "password"

    this.inputTarget.type = visible ? "text" : "password"
    // ボタンの名前（パスワードを表示する）は変えず、押された状態かどうかで伝える
    this.buttonTarget.setAttribute("aria-pressed", visible)
  }
}
