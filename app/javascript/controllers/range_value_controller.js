import { Controller } from "@hotwired/stimulus"

// Показывает текущее значение ползунка рядом с ним
export default class extends Controller {
  static targets = ["input", "output"]

  connect() { this.update() }

  update() {
    this.outputTarget.textContent = this.inputTarget.value === "" ? "—" : this.inputTarget.value
  }
}
