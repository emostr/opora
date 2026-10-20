ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "test_helpers/session_test_helper"

# Контент (методики, сюжеты, справочники) — из настоящих сидов. Загрузка идемпотентна,
# поэтому выполняем её на каждом прогоне: правки YAML сразу попадают в тесты.
$stdout = StringIO.new
Rails.application.load_seed
$stdout = STDOUT

module ActiveSupport
  class TestCase
    fixtures :all

    # Так выглядит шифротекст из браузера (AES-GCM): сервер видит только эту форму
    def fake_ciphertext
      { v: 1, iv: Base64.strict_encode64(SecureRandom.bytes(12)), ct: Base64.strict_encode64(SecureRandom.bytes(64)) }.to_json
    end

    def fake_diary_key_params
      { password_salt: Base64.strict_encode64(SecureRandom.bytes(16)), recovery_salt: Base64.strict_encode64(SecureRandom.bytes(16)),
        password_wrapped_key: Base64.strict_encode64(SecureRandom.bytes(60)), recovery_wrapped_key: Base64.strict_encode64(SecureRandom.bytes(60)),
        kdf_iterations: 600_000 }
    end

    def answer_all!(attempt, pick: :first)
      attempt.assessment.questions.includes(:options).each do |question|
        attempt.answer!(question, question.options.public_send(pick))
      end
      attempt.reload
    end
  end
end
