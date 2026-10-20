import { Controller } from "@hotwired/stimulus"
import { forgetKeys } from "lib/diary_crypto"

// Выход из аккаунта: стираем ключи дневника с устройства (сервер дополнительно шлёт Clear-Site-Data)
export default class extends Controller {
  forget() {
    forgetKeys()
  }
}
