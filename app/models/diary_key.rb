# Ключ дневника пользователя в завёрнутом виде.
#
# Сам ключ (AES-256) создаётся в браузере и никогда не покидает его в открытом виде. Сервер хранит две
# «обёртки» этого ключа: ключом из пароля (PBKDF2-SHA256) и ключом восстановления. Развернуть их можно
# только зная пароль или ключ восстановления — у сервера нет ни того, ни другого в пригодном для этого виде.
class DiaryKey < ApplicationRecord
  SALT_BYTES = 16
  WRAPPED_KEY_BYTES = 12 + 32 + 16 # IV AES-GCM + ключ + тег аутентификации
  ITERATIONS = (100_000..10_000_000)
  BASE64 = %r{\A[A-Za-z0-9+/]+={0,2}\z}

  belongs_to :user

  validates :kdf_iterations, inclusion: { in: ITERATIONS }
  validate :material_has_expected_shape

  # Данные, нужные браузеру для разворачивания ключа
  def client_params
    {
      vault_id: id,
      password_salt: password_salt, password_wrapped_key: password_wrapped_key,
      recovery_salt: recovery_salt, recovery_wrapped_key: recovery_wrapped_key,
      kdf_iterations: kdf_iterations
    }
  end

  private
    def material_has_expected_shape
      { password_salt: SALT_BYTES, recovery_salt: SALT_BYTES,
        password_wrapped_key: WRAPPED_KEY_BYTES, recovery_wrapped_key: WRAPPED_KEY_BYTES }.each do |attribute, bytes|
        value = public_send(attribute).to_s
        valid = value.match?(BASE64) && Base64.strict_decode64(value).bytesize == bytes rescue false
        errors.add(attribute, "имеет неверный формат") unless valid
      end
    end
end
