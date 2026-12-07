import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "button"]

  toggle() {
    const visible = this.inputTarget.type === "password"

    this.inputTarget.type = visible ? "text" : "password"
    // ボタンの名前（パスワードを表示する）は変えず、押された状態かどうかで伝える
    this.buttonTarget.setAttribute("aria-pressed", visible)
  }
}
