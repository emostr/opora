import { Controller } from "@hotwired/stimulus"

// Квадратное дыхание: круг растёт на вдохе и сжимается на выдохе,
// точка обходит квадрат — по стороне на каждую фазу.
const PHASES = ["Вдох", "Задержка", "Выдох", "Задержка"]
const R_MIN = 60
const R_MAX = 96
const CORNERS = [[12, 12], [212, 12], [212, 212], [12, 212]]

export default class extends Controller {
  static targets = ["circle", "dot", "phase", "count", "button", "cycles", "vibrate"]
  static values = { pattern: Array }

  connect() {
    this.running = false
    this.elapsed = 0
    this.render(0)
  }

  disconnect() {
    this.stop()
  }

  toggle() {
    this.running ? this.stop() : this.start()
  }

  start() {
    this.running = true
    this.last = performance.now()
    this.buttonTarget.textContent = "Пауза"
    this.wakeLock()
    const tick = (now) => {
      if (!this.running) return
      this.elapsed += (now - this.last) / 1000
      this.last = now
      this.render(this.elapsed)
      this.frame = requestAnimationFrame(tick)
    }
    this.frame = requestAnimationFrame(tick)
  }

  stop() {
    this.running = false
    cancelAnimationFrame(this.frame)
    if (this.hasButtonTarget) this.buttonTarget.textContent = this.elapsed > 0 ? "Продолжить" : "Начать"
    this.lock?.release?.().catch(() => {})
    this.lock = null
  }

  setPattern(event) {
    this.patternValue = JSON.parse(event.target.value)
    this.elapsed = 0
    this.render(0)
  }

  render(t) {
    const pattern = this.patternValue
    const total = pattern.reduce((a, b) => a + b, 0)
    const cycle = Math.floor(t / total)
    let rest = t % total
    let phase = 0
    while (phase < 3 && rest >= pattern[phase]) { rest -= pattern[phase]; phase++ }
    const duration = pattern[phase] || 1
    const progress = Math.min(rest / duration, 1)
    const eased = 0.5 - Math.cos(Math.PI * progress) / 2

    const radius = [R_MIN + (R_MAX - R_MIN) * eased, R_MAX, R_MAX - (R_MAX - R_MIN) * eased, R_MIN][phase]
    this.circleTarget.setAttribute("r", radius.toFixed(1))

    const [x1, y1] = CORNERS[phase]
    const [x2, y2] = CORNERS[(phase + 1) % 4]
    this.dotTarget.setAttribute("x", (x1 + (x2 - x1) * progress).toFixed(1))
    this.dotTarget.setAttribute("y", (y1 + (y2 - y1) * progress).toFixed(1))

    if (t === 0 && !this.running) {
      this.phaseTarget.textContent = "Готов(а)?"
      this.countTarget.textContent = ""
      this.cyclesTarget.textContent = ""
      return
    }
    const label = PHASES[phase]
    if (this.phaseTarget.textContent !== label) {
      this.phaseTarget.textContent = label
      if (this.vibrateTarget.checked && navigator.vibrate) navigator.vibrate(phase === 0 ? [60, 40, 60] : 40)
    }
    this.countTarget.textContent = Math.max(1, Math.ceil(duration - rest))
    this.cyclesTarget.textContent = cycle > 0 ? `Циклов: ${cycle}` : ""
  }

  // Не даём экрану погаснуть, пока человек дышит
  async wakeLock() {
    try { this.lock = await navigator.wakeLock?.request("screen") } catch (e) { this.lock = null }
  }
}
