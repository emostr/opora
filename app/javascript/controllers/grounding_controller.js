import { Controller } from "@hotwired/stimulus"

// Пошаговые миссии заземления. Ничего не отправляется на сервер.
const NEED_GREEN = 3
const HOLD_MS = 5000

export default class extends Controller {
  static targets = ["step", "found", "object", "scene", "progress", "nextButton", "restart",
                    "holdFill", "holdLabel", "better", "same"]

  connect() {
    this.index = 0
    this.found = new Set()
    this.show()
  }

  pick(event) {
    event.preventDefault()
    const el = event.currentTarget
    const name = el.getAttribute("aria-label")
    if (event.params.green) {
      if (this.found.has(el)) return
      this.found.add(el)
      el.querySelector("rect").setAttribute("stroke", "var(--sage)")
      el.setAttribute("aria-pressed", "true")
      this.foundTarget.textContent = this.found.size >= NEED_GREEN
        ? "Отлично! Все зелёные найдены. Можно идти дальше."
        : `Найдено: ${this.found.size} из ${NEED_GREEN} — это ${name}`
      if (this.found.size >= NEED_GREEN) this.highlightNext()
    } else {
      this.foundTarget.textContent = `Это ${name}. Не зелёный — ищем дальше`
      this.sceneTarget.classList.remove("animate-shake")
      void this.sceneTarget.offsetWidth
      this.sceneTarget.classList.add("animate-shake")
    }
  }

  tap(event) {
    const button = event.currentTarget
    button.setAttribute("aria-pressed", button.getAttribute("aria-pressed") === "true" ? "false" : "true")
    const step = this.stepTargets[this.index]
    const all = step.querySelectorAll("[aria-pressed]")
    if ([...all].every((b) => b.getAttribute("aria-pressed") === "true")) this.highlightNext()
  }

  holdStart(event) {
    if (event.repeat || this.holdTimer) return
    event.preventDefault()
    const started = performance.now()
    this.holdLabelTarget.textContent = "Выдыхай… стопы на полу…"
    const tick = () => {
      const p = Math.min((performance.now() - started) / HOLD_MS, 1)
      this.holdFillTarget.style.width = `${p * 100}%`
      if (p >= 1) {
        this.holdTimer = null
        this.holdLabelTarget.textContent = "Ты на опоре. Отлично"
        this.highlightNext()
        return
      }
      this.holdTimer = requestAnimationFrame(tick)
    }
    this.holdTimer = requestAnimationFrame(tick)
  }

  holdEnd() {
    if (!this.holdTimer) return
    cancelAnimationFrame(this.holdTimer)
    this.holdTimer = null
    this.holdFillTarget.style.width = "0"
    this.holdLabelTarget.textContent = "Ещё раз — удерживай 5 секунд"
  }

  prevent(event) { event.preventDefault() }

  next() {
    if (this.index < this.stepTargets.length - 1) {
      this.index++
      this.show()
      this.element.scrollIntoView({ behavior: "smooth", block: "start" })
    }
  }

  restart() {
    this.index = 0
    this.found.clear()
    this.objectTargets.forEach((el) => { el.querySelector("rect").setAttribute("stroke", "transparent"); el.removeAttribute("aria-pressed") })
    this.element.querySelectorAll("[data-action='grounding#tap']").forEach((b) => b.setAttribute("aria-pressed", "false"))
    this.foundTarget.textContent = `Найдено: 0 из ${NEED_GREEN}`
    this.betterTarget.hidden = true
    this.sameTarget.hidden = true
    this.show()
  }

  better() { this.betterTarget.hidden = false; this.sameTarget.hidden = true }
  same() { this.sameTarget.hidden = false; this.betterTarget.hidden = true }

  show() {
    this.stepTargets.forEach((step, i) => { step.hidden = i !== this.index })
    const last = this.index === this.stepTargets.length - 1
    this.nextButtonTarget.hidden = last
    this.nextButtonTarget.classList.remove("btn-lamp")
    this.nextButtonTarget.textContent = "Пропустить →"
    this.restartTarget.hidden = !last
    this.progressTarget.textContent = last ? "" : `${this.index + 1} / ${this.stepTargets.length - 1}`
  }

  highlightNext() {
    this.nextButtonTarget.classList.add("btn-lamp")
    this.nextButtonTarget.textContent = "Дальше →"
  }
}
