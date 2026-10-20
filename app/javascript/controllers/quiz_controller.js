import { Controller } from "@hotwired/stimulus"

// Горячие клавиши 1–9 для вариантов ответа
export default class extends Controller {
  static targets = ["option"]

  // Пока ответ отправляется, карточка не принимает повторных нажатий
  lock() {
    this.element.inert = true
    this.element.classList.add("opacity-60", "transition-opacity")
  }

  shortcut(event) {
    if (this.element.inert) return
    if (event.ctrlKey || event.metaKey || event.altKey) return
    if (event.target.closest("input, textarea, select")) return
    const index = parseInt(event.key, 10) - 1
    const option = this.optionTargets[index]
    if (option) {
      event.preventDefault()
      option.click()
    }
  }
}
