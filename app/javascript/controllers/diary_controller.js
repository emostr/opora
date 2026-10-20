import { Controller } from "@hotwired/stimulus"
import * as diary from "lib/diary_crypto"

// Сейф дневника: разблокирует ключ на устройстве, расшифровывает записи на странице
// и шифрует форму перед отправкой. Открытый текст на сервер не уходит никогда.
export default class extends Controller {
  static targets = ["locked", "content", "unsupported", "password", "recovery", "unlockError",
                    "rewrap", "rewrapPassword", "rewrapError", "entry", "form", "formError"]
  static values = { userId: Number, vault: Object, rewrapUrl: String, prompt: { type: Boolean, default: true } }

  async connect() {
    if (!diary.isSupported()) {
      if (this.hasUnsupportedTarget) this.unsupportedTarget.hidden = false
      return
    }
    this.key = await diary.recallKey(this.userIdValue, this.vaultValue.vault_id)
    if (this.key) await this.reveal()
    else if (this.promptValue) this.lock()
  }

  // ---------- Разблокировка ----------

  lock() {
    this.contentTargets.forEach((el) => { el.hidden = true })
    if (!this.hasLockedTarget) return
    this.lockedTarget.hidden = false
    this.passwordTarget.focus()
  }

  async unlock(event) {
    event.preventDefault()
    this.say(this.unlockErrorTarget, "")
    const button = event.submitter
    busy(button, "Расшифровываю…")
    try {
      const key = await diary.unlockWithPassword(this.vaultValue, this.passwordTarget.value)
      this.passwordTarget.value = ""
      await this.remember(key)
    } catch (e) {
      this.say(this.unlockErrorTarget, "Пароль не подошёл. Если вы недавно сбрасывали пароль — используйте ключ восстановления ниже.")
    } finally {
      idle(button)
    }
  }

  async unlockWithRecovery(event) {
    event.preventDefault()
    this.say(this.unlockErrorTarget, "")
    const code = this.recoveryTarget.value
    if (!diary.isRecoveryCodeComplete(code)) {
      return this.say(this.unlockErrorTarget, "Ключ восстановления — 32 символа (8 групп по 4). Проверьте, всё ли введено.")
    }
    const button = event.submitter
    busy(button, "Проверяю ключ…")
    try {
      const { key, rewrap } = await diary.unlockWithRecoveryCode(this.vaultValue, code)
      this.recoveryTarget.value = ""
      this.pendingRewrap = rewrap
      this.key = key
      await diary.rememberKey(this.userIdValue, this.vaultValue.vault_id, key)
      this.lockedTarget.querySelectorAll("[data-unlock-step]").forEach((el) => { el.hidden = true })
      this.rewrapTarget.hidden = false
      this.rewrapPasswordTarget.focus()
    } catch (e) {
      this.say(this.unlockErrorTarget, "Ключ восстановления не подошёл.")
    } finally {
      idle(button)
    }
  }

  // После восстановления заворачиваем ключ текущим паролем — дальше дневник снова открывается паролем
  async rewrap(event) {
    event.preventDefault()
    this.say(this.rewrapErrorTarget, "")
    const password = this.rewrapPasswordTarget.value
    const button = event.submitter
    busy(button, "Сохраняю…")
    try {
      const record = await this.pendingRewrap(password)
      const response = await fetch(this.rewrapUrlValue, {
        method: "PATCH",
        headers: { "Content-Type": "application/json", "Accept": "application/json", "X-CSRF-Token": csrfToken() },
        body: JSON.stringify({ current_password: password, diary_key: record })
      })
      const body = await response.json().catch(() => ({}))
      if (!response.ok) return this.say(this.rewrapErrorTarget, body.error || "Не получилось. Попробуйте ещё раз.")
      this.vaultValue = { ...this.vaultValue, ...record }
      this.pendingRewrap = null
      this.rewrapPasswordTarget.value = ""
      await this.reveal()
    } finally {
      idle(button)
    }
  }

  skipRewrap() {
    this.pendingRewrap = null
    this.reveal()
  }

  async remember(key) {
    this.key = key
    await diary.rememberKey(this.userIdValue, this.vaultValue.vault_id, key)
    await this.reveal()
  }

  // ---------- Расшифровка на странице ----------

  async reveal() {
    if (this.hasLockedTarget) this.lockedTarget.hidden = true
    await Promise.all(this.entryTargets.map((el) => this.decryptInto(el)))
    await Promise.all(this.formTargets.map((form) => this.fillForm(form)))
    this.contentTargets.forEach((el) => { el.hidden = false })
  }

  async entryTargetConnected(el) {
    if (this.key) await this.decryptInto(el)
  }

  async decryptInto(el) {
    if (el.dataset.decrypted) return
    let data
    try {
      data = await diary.decryptEntry(this.key, this.userIdValue, el.dataset.payload)
    } catch (e) {
      el.querySelectorAll("[data-field=title]").forEach((node) => { node.textContent = "Не удалось расшифровать" })
      return
    }
    const before = data.emotion_intensity_before
    const after = data.emotion_intensity_after
    const values = {
      ...data,
      preview: data.automatic_thought || data.body || "",
      intensity_drop: Number.isFinite(before) && Number.isFinite(after) && before > after ? before - after : "",
      intensity: Number.isFinite(before) && Number.isFinite(after) ? `${before}% → ${after}%` : ""
    }
    el.querySelectorAll("[data-field]").forEach((node) => {
      const value = values[node.dataset.field]
      node.textContent = value || node.dataset.default || ""
    })
    el.querySelectorAll("[data-section]").forEach((node) => {
      node.hidden = !values[node.dataset.section] && values[node.dataset.section] !== 0
    })
    const distortions = data.distortions || []
    el.querySelectorAll("[data-distortion]").forEach((node) => { node.hidden = !distortions.includes(node.dataset.distortion) })
    el.querySelectorAll("[data-distortions-section]").forEach((node) => { node.hidden = distortions.length === 0 })
    el.dataset.decrypted = "true"
  }

  // ---------- Шифрование формы ----------

  async fillForm(form) {
    const payload = form.querySelector("[data-diary-payload]")?.value
    if (!payload || form.dataset.filled) return
    try {
      const data = await diary.decryptEntry(this.key, this.userIdValue, payload)
      form.querySelectorAll("[data-plain]").forEach((field) => {
        const value = data[field.dataset.plain]
        if (value !== undefined && value !== null) {
          field.value = value
          field.dispatchEvent(new Event("input", { bubbles: true }))
        }
      })
      form.querySelectorAll("[data-plain-list=distortions]").forEach((box) => {
        box.checked = (data.distortions || []).includes(box.value)
      })
      form.dataset.filled = "true"
    } catch (e) {
      this.say(form.querySelector("[data-diary-target=formError]"), "Не удалось расшифровать запись этим ключом.")
    }
  }

  async submit(event) {
    const form = event.target
    if (form.dataset.encrypted === "true") {
      delete form.dataset.encrypted
      return // второй проход: шифротекст уже в форме, отправляет Turbo
    }
    event.preventDefault()
    if (!this.key) return this.lock()

    const errorTarget = form.querySelector("[data-diary-target=formError]")
    this.say(errorTarget, "")
    const missing = [...form.querySelectorAll("[data-required]")].find((field) => !field.value.trim())
    if (missing) {
      this.say(errorTarget, missing.dataset.required)
      return missing.focus()
    }

    const data = {}
    form.querySelectorAll("[data-plain]").forEach((field) => {
      data[field.dataset.plain] = field.type === "range" ? Number(field.value) : field.value.trim()
    })
    data.distortions = [...form.querySelectorAll("[data-plain-list=distortions]:checked")].map((box) => box.value)

    form.querySelector("[data-diary-payload]").value = await diary.encryptEntry(this.key, this.userIdValue, data)
    form.dataset.encrypted = "true"
    form.requestSubmit(event.submitter)
  }

  say(target, message) {
    if (!target) return
    target.textContent = message
    target.hidden = !message
  }
}

function busy(button, label) {
  if (!button) return
  button.dataset.label = button.textContent
  button.textContent = label
  button.disabled = true
}

function idle(button) {
  if (!button?.dataset.label) return
  button.textContent = button.dataset.label
  button.disabled = false
}

function csrfToken() {
  return document.querySelector("meta[name=csrf-token]")?.content
}
