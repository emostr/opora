// node --test test/javascript — проверка шифрования дневника на том же WebCrypto, что и в браузере
import { test } from "node:test"
import assert from "node:assert/strict"
import {
  createVault, unlockWithPassword, unlockWithRecoveryCode, encryptEntry, decryptEntry,
  generateRecoveryCode, normalizeRecoveryCode, isRecoveryCodeComplete, fromBase64, KDF_ITERATIONS
} from "../../app/javascript/lib/diary_crypto.js"

const FAST = 1_000 // в тестах ускоряем PBKDF2; формат и алгоритмы те же
const entry = { situation: "Начальник не ответил", automatic_thought: "Он мной недоволен", distortions: ["mind_reading"] }

test("vault record has the shape the server validates", async () => {
  const { record, recoveryCode } = await createVault("секретный пароль", FAST)
  assert.equal(fromBase64(record.password_salt).length, 16)
  assert.equal(fromBase64(record.recovery_salt).length, 16)
  assert.equal(fromBase64(record.password_wrapped_key).length, 60)
  assert.equal(fromBase64(record.recovery_wrapped_key).length, 60)
  assert.match(recoveryCode, /^([0-9A-HJKMNP-TV-Z]{4}-){7}[0-9A-HJKMNP-TV-Z]{4}$/)
})

test("default KDF strength is 600 000 PBKDF2 iterations", async () => {
  const { record } = await createVault("пароль", undefined)
  assert.equal(record.kdf_iterations, KDF_ITERATIONS)
  assert.equal(KDF_ITERATIONS, 600_000)
})

test("entry round-trips and ciphertext contains no plaintext", async () => {
  const { key } = await createVault("пароль", FAST)
  const payload = await encryptEntry(key, 7, entry)
  assert.doesNotMatch(payload, /Начальник|недоволен|mind_reading/)
  assert.deepEqual(await decryptEntry(key, 7, payload), entry)
})

test("the same text encrypts differently every time", async () => {
  const { key } = await createVault("пароль", FAST)
  assert.notEqual(await encryptEntry(key, 1, entry), await encryptEntry(key, 1, entry))
})

test("password unlocks the same key; wrong password fails", async () => {
  const { key, record } = await createVault("верный пароль", FAST)
  const payload = await encryptEntry(key, 1, entry)
  const reopened = await unlockWithPassword(record, "верный пароль")
  assert.deepEqual(await decryptEntry(reopened, 1, payload), entry)
  await assert.rejects(unlockWithPassword(record, "неверный пароль"))
})

test("recovery code unlocks and re-wraps for a new password", async () => {
  const { key, record, recoveryCode } = await createVault("старый пароль", FAST)
  const payload = await encryptEntry(key, 1, entry)

  const sloppy = recoveryCode.toLowerCase().replace(/-/g, " ").replace(/0/g, "o")
  const { key: recovered, rewrap } = await unlockWithRecoveryCode(record, sloppy)
  assert.deepEqual(await decryptEntry(recovered, 1, payload), entry)

  const updated = { ...record, ...(await rewrap("новый пароль")) }
  const reopened = await unlockWithPassword(updated, "новый пароль")
  assert.deepEqual(await decryptEntry(reopened, 1, payload), entry)
  await assert.rejects(unlockWithPassword(updated, "старый пароль"))
})

test("wrong recovery code fails", async () => {
  const { record } = await createVault("пароль", FAST)
  await assert.rejects(unlockWithRecoveryCode(record, generateRecoveryCode()))
})

test("ciphertext is bound to its owner", async () => {
  const { key } = await createVault("пароль", FAST)
  const payload = await encryptEntry(key, 1, entry)
  await assert.rejects(decryptEntry(key, 2, payload), "запись нельзя подсунуть другому пользователю")
})

test("tampered ciphertext is rejected", async () => {
  const { key } = await createVault("пароль", FAST)
  const data = JSON.parse(await encryptEntry(key, 1, entry))
  const bytes = fromBase64(data.ct)
  bytes[0] ^= 1
  data.ct = Buffer.from(bytes).toString("base64")
  await assert.rejects(decryptEntry(key, 1, JSON.stringify(data)))
})

test("unlocked key cannot be exported", async () => {
  const { key, record } = await createVault("пароль", FAST)
  assert.equal(key.extractable, false)
  assert.equal((await unlockWithPassword(record, "пароль")).extractable, false)
  await assert.rejects(crypto.subtle.exportKey("raw", key))
})

test("recovery code normalization", () => {
  const code = generateRecoveryCode()
  assert.ok(isRecoveryCodeComplete(code))
  assert.ok(isRecoveryCodeComplete(code.toLowerCase().replace(/-/g, "  ")))
  assert.ok(!isRecoveryCodeComplete(code.slice(0, 20)))
  assert.equal(normalizeRecoveryCode("abcd-oil1"), "ABCD0111")
})
