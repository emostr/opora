// Шифрование дневника в браузере (WebCrypto, без сторонних библиотек).
//
//   ключ дневника (DEK)  — случайный AES-256-GCM, шифрует записи; в открытом виде не покидает браузер
//   ключ из пароля (KEK) — PBKDF2-SHA256(пароль, соль, 600 000 итераций), «заворачивает» DEK
//   ключ восстановления  — 160 случайных бит, отдельно «заворачивает» тот же DEK
//
// Сервер хранит только завёрнутый DEK и шифротекст записей.

export const KDF_ITERATIONS = 600_000
const FORMAT_VERSION = 1
const SALT_BYTES = 16
const IV_BYTES = 12
const RECOVERY_BYTES = 20
const CROCKFORD = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

const encoder = new TextEncoder()
const decoder = new TextDecoder()

export function isSupported() {
  return Boolean(globalThis.crypto?.subtle)
}

// ---------- Кодирование ----------

export function toBase64(bytes) {
  let binary = ""
  for (const byte of bytes) binary += String.fromCharCode(byte)
  return btoa(binary)
}

export function fromBase64(text) {
  return Uint8Array.from(atob(text), (char) => char.charCodeAt(0))
}

function randomBytes(length) {
  return crypto.getRandomValues(new Uint8Array(length))
}

function concat(a, b) {
  const result = new Uint8Array(a.length + b.length)
  result.set(a)
  result.set(b, a.length)
  return result
}

// ---------- Ключ восстановления: 32 символа Crockford Base32, группы по 4 ----------

export function generateRecoveryCode() {
  const bytes = randomBytes(RECOVERY_BYTES)
  let bits = 0
  let value = 0
  let output = ""
  for (const byte of bytes) {
    value = (value << 8) | byte
    bits += 8
    while (bits >= 5) {
      output += CROCKFORD[(value >>> (bits - 5)) & 31]
      bits -= 5
    }
  }
  return output.match(/.{4}/g).join("-")
}

// Прощаем пробелы, дефисы, регистр и путаницу O/0, I/L/1
export function normalizeRecoveryCode(code) {
  return code.toUpperCase().replace(/O/g, "0").replace(/[IL]/g, "1").replace(/[^0-9A-Z]/g, "")
}

export function isRecoveryCodeComplete(code) {
  const normalized = normalizeRecoveryCode(code)
  return normalized.length === 32 && [...normalized].every((char) => CROCKFORD.includes(char))
}

// ---------- Ключи ----------

async function deriveKek(secret, saltBase64, iterations) {
  const material = await crypto.subtle.importKey("raw", encoder.encode(secret.normalize("NFKC")), "PBKDF2", false, ["deriveKey"])
  return crypto.subtle.deriveKey(
    { name: "PBKDF2", hash: "SHA-256", salt: fromBase64(saltBase64), iterations },
    material,
    { name: "AES-GCM", length: 256 },
    false,
    ["wrapKey", "unwrapKey"]
  )
}

async function wrap(dek, kek) {
  const iv = randomBytes(IV_BYTES)
  const wrapped = await crypto.subtle.wrapKey("raw", dek, kek, { name: "AES-GCM", iv })
  return toBase64(concat(iv, new Uint8Array(wrapped)))
}

async function unwrap(wrappedBase64, kek, extractable) {
  const bytes = fromBase64(wrappedBase64)
  return crypto.subtle.unwrapKey(
    "raw", bytes.slice(IV_BYTES), kek, { name: "AES-GCM", iv: bytes.slice(0, IV_BYTES) },
    { name: "AES-GCM", length: 256 }, extractable, ["encrypt", "decrypt"]
  )
}

// Ключ, который остаётся в браузере, делаем неэкспортируемым: его нельзя вытащить даже скриптом
async function lockDown(dek) {
  const raw = await crypto.subtle.exportKey("raw", dek)
  return crypto.subtle.importKey("raw", raw, { name: "AES-GCM" }, false, ["encrypt", "decrypt"])
}

async function wrapWithSecret(dek, secret, iterations) {
  const salt = toBase64(randomBytes(SALT_BYTES))
  return { salt, wrapped: await wrap(dek, await deriveKek(secret, salt, iterations)) }
}

// Новый дневник: ключ, две обёртки и код восстановления (показывается пользователю один раз)
export async function createVault(password, iterations = KDF_ITERATIONS) {
  const dek = await crypto.subtle.generateKey({ name: "AES-GCM", length: 256 }, true, ["encrypt", "decrypt"])
  const recoveryCode = generateRecoveryCode()
  const byPassword = await wrapWithSecret(dek, password, iterations)
  const byRecovery = await wrapWithSecret(dek, normalizeRecoveryCode(recoveryCode), iterations)
  return {
    key: await lockDown(dek),
    recoveryCode,
    record: {
      password_salt: byPassword.salt,
      password_wrapped_key: byPassword.wrapped,
      recovery_salt: byRecovery.salt,
      recovery_wrapped_key: byRecovery.wrapped,
      kdf_iterations: iterations
    }
  }
}

// Открыть дневник паролем. Неверный пароль — исключение (тег AES-GCM не сойдётся)
export async function unlockWithPassword(vault, password) {
  const kek = await deriveKek(password, vault.password_salt, vault.kdf_iterations)
  return unwrap(vault.password_wrapped_key, kek, false)
}

// Открыть ключом восстановления. Возвращает и экспортируемый ключ — чтобы сразу завернуть его новым паролем
export async function unlockWithRecoveryCode(vault, code) {
  const kek = await deriveKek(normalizeRecoveryCode(code), vault.recovery_salt, vault.kdf_iterations)
  const dek = await unwrap(vault.recovery_wrapped_key, kek, true)
  return { key: await lockDown(dek), rewrap: (password) => rewrapForPassword(dek, password, vault.kdf_iterations) }
}

async function rewrapForPassword(dek, password, iterations) {
  const { salt, wrapped } = await wrapWithSecret(dek, password, iterations)
  return { password_salt: salt, password_wrapped_key: wrapped, kdf_iterations: iterations }
}

// ---------- Записи ----------

function additionalData(userId) {
  return encoder.encode(`opora:journal:v${FORMAT_VERSION}:user:${userId}`)
}

export async function encryptEntry(key, userId, data) {
  const iv = randomBytes(IV_BYTES)
  const ciphertext = await crypto.subtle.encrypt(
    { name: "AES-GCM", iv, additionalData: additionalData(userId) }, key, encoder.encode(JSON.stringify(data))
  )
  return JSON.stringify({ v: FORMAT_VERSION, iv: toBase64(iv), ct: toBase64(new Uint8Array(ciphertext)) })
}

export async function decryptEntry(key, userId, payload) {
  const { v, iv, ct } = JSON.parse(payload)
  if (v !== FORMAT_VERSION) throw new Error(`Неизвестная версия формата: ${v}`)
  const plaintext = await crypto.subtle.decrypt(
    { name: "AES-GCM", iv: fromBase64(iv), additionalData: additionalData(userId) }, key, fromBase64(ct)
  )
  return JSON.parse(decoder.decode(plaintext))
}

// ---------- Хранение ключа на устройстве ----------
// IndexedDB хранит CryptoKey как есть (неэкспортируемым). Если IndexedDB недоступна
// (приватный режим некоторых браузеров) — держим ключ в памяти до закрытия вкладки.

const memory = new Map()
const DB_NAME = "opora-diary"
const STORE = "keys"

function openDatabase() {
  return new Promise((resolve, reject) => {
    if (!globalThis.indexedDB) return reject(new Error("IndexedDB недоступна"))
    const request = indexedDB.open(DB_NAME, 1)
    request.onupgradeneeded = () => request.result.createObjectStore(STORE)
    request.onsuccess = () => resolve(request.result)
    request.onerror = () => reject(request.error)
  })
}

async function withStore(mode, action) {
  const db = await openDatabase()
  try {
    return await new Promise((resolve, reject) => {
      const transaction = db.transaction(STORE, mode)
      const request = action(transaction.objectStore(STORE))
      transaction.oncomplete = () => resolve(request?.result)
      transaction.onerror = () => reject(transaction.error)
    })
  } finally {
    db.close()
  }
}

const storageKey = (userId, vaultId) => `user:${userId}:vault:${vaultId}`

export async function rememberKey(userId, vaultId, key) {
  memory.set(storageKey(userId, vaultId), key)
  try { await withStore("readwrite", (store) => store.put(key, storageKey(userId, vaultId))) } catch (e) { /* остаётся в памяти */ }
}

export async function recallKey(userId, vaultId) {
  const id = storageKey(userId, vaultId)
  if (memory.has(id)) return memory.get(id)
  try {
    const key = await withStore("readonly", (store) => store.get(id))
    if (key) memory.set(id, key)
    return key || null
  } catch (e) {
    return null
  }
}

export async function forgetKeys() {
  memory.clear()
  try { await withStore("readwrite", (store) => store.clear()) } catch (e) { /* нечего стирать */ }
}
