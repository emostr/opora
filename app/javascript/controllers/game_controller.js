import { Controller } from "@hotwired/stimulus"

// После хода экран игры перерисовывается — возвращаем читателя к началу сцены
export default class extends Controller {
  static values = { scroll: Boolean }

  lock() {
    this.element.querySelectorAll("form button").forEach((button) => { button.disabled = true })
  }

  connect() {
    if (!this.scrollValue) return
    const top = this.element.getBoundingClientRect().top
    if (top < 0) this.element.scrollIntoView({ behavior: "smooth", block: "start" })
  }
}
