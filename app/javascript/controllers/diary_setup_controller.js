import { Controller } from "@hotwired/stimulus"
import * as diary from "lib/diary_crypto"

// Создание ключа дневника: ключ генерируется в браузере, на сервер уходят только «обёртки».
export default class extends Controller {
  static targets = ["intro", "recovery", "password", "understand", "code", "saved", "finish", "error", "unsupported", "copy"]
  static values = { createUrl: String, journalUrl: String, userId: Number }

  connect() {
    if (!diary.isSupported()) {
      this.unsupportedTarget.hidden = false
      this.introTarget.hidden = true
    }
  }

  async prepare(event) {
    event.preventDefault()
    this.error("")
    if (!this.understandTarget.checked) return this.error("Отметьте, что понимаете цену полной приватности.")
    if (!this.passwordTarget.value) return this.error("Введите пароль от аккаунта.")

    const button = event.submitter
    this.busy(button, "Создаю ключ…")
    try {
      this.password = this.passwordTarget.value
      this.vault = await diary.createVault(this.password)
      this.codeTarget.textContent = this.vault.recoveryCode
      this.introTarget.hidden = true
      this.recoveryTarget.hidden = false
      this.recoveryTarget.scrollIntoView({ block: "start" })
    } finally {
      this.idle(button)
    }
  }

  toggleFinish() {
    this.finishTarget.disabled = !this.savedTarget.checked
  }

  async copy() {
    try {
      await navigator.clipboard.writeText(this.vault.recoveryCode)
      this.copyTarget.textContent = "Скопировано ✓"
    } catch (e) {
      this.copyTarget.textContent = "Выделите и скопируйте вручную"
    }
  }

  download() {
    const text = [
      "Опора — ключ восстановления дневника",
      "",
      this.vault.recoveryCode,
      "",
      "Ключ открывает дневник после входа в аккаунт. Если вы потеряете пароль, восстановить доступ к аккаунту не получится.",
      "Храните его отдельно от пароля: на бумаге или в менеджере паролей. Никому не показывайте."
    ].join("\n")
    const link = document.createElement("a")
    link.href = URL.createObjectURL(new Blob([text], { type: "text/plain;charset=utf-8" }))
    link.download = "opora-klyuch-vosstanovleniya.txt"
    link.click()
    setTimeout(() => URL.revokeObjectURL(link.href), 1000)
  }

  async finish(event) {
    const button = event.currentTarget
    this.busy(button, "Сохраняю…")
    try {
      const response = await fetch(this.createUrlValue, {
        method: "POST",
        headers: { "Content-Type": "application/json", "Accept": "application/json", "X-CSRF-Token": csrfToken() },
        body: JSON.stringify({ current_password: this.password, diary_key: this.vault.record })
      })
      const body = await response.json().catch(() => ({}))
      if (!response.ok) {
        // Неверный пароль — возвращаемся к первому шагу, ключ будет создан заново
        this.recoveryTarget.hidden = true
        this.introTarget.hidden = false
        this.passwordTarget.value = ""
        this.vault = null
        return this.error(body.error || "Не удалось сохранить ключ. Попробуйте ещё раз.")
      }
      await diary.rememberKey(this.userIdValue, body.vault_id, this.vault.key)
      this.password = null
      window.Turbo.visit(this.journalUrlValue)
    } finally {
      this.idle(button)
    }
  }

  error(message) {
    this.errorTarget.textContent = message
    this.errorTarget.hidden = !message
  }

  busy(button, label) {
    if (!button) return
    button.dataset.label = button.textContent
    button.textContent = label
    button.disabled = true
  }

  idle(button) {
    if (!button?.dataset.label) return
    button.textContent = button.dataset.label
    button.disabled = false
  }
}

function csrfToken() {
  return document.querySelector("meta[name=csrf-token]")?.content
}
