# Запись дневника. Текст, отмеченные искажения и сила эмоций зашифрованы в браузере (поле payload).
# Открыто хранятся только дата, тип записи и оценка настроения — для графика в кабинете.
class JournalEntry < ApplicationRecord
  MAX_PAYLOAD = 200_000

  belongs_to :user

  enum :kind, { free: 0, thought_record: 1 }

  # Второй слой: серверное шифрование поверх браузерного (защищает и структуру шифротекста)
  encrypts :payload

  validates :entry_on, presence: true
  validates :mood, inclusion: { in: 1..10 }, allow_nil: true
  validates :payload, presence: true, length: { maximum: MAX_PAYLOAD }
  validate :payload_is_client_ciphertext

  scope :recent_first, -> { order(entry_on: :desc, created_at: :desc) }

  def default_title
    thought_record? ? "Дневник мыслей" : "Запись"
  end

  private
    # Сервер не может проверить содержимое — только то, что пришёл шифротекст, а не открытый текст
    def payload_is_client_ciphertext
      return if payload.blank?

      data = JSON.parse(payload)
      valid = data.is_a?(Hash) && data["v"] == 1 &&
              data["iv"].to_s.match?(DiaryKey::BASE64) && Base64.strict_decode64(data["iv"]).bytesize == 12 &&
              data["ct"].to_s.match?(DiaryKey::BASE64)
      errors.add(:payload, "должна быть зашифрована в браузере") unless valid
    rescue JSON::ParserError, ArgumentError
      errors.add(:payload, "должна быть зашифрована в браузере")
    end
end
