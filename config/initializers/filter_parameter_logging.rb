# Чувствительные параметры не попадают в логи.
# Для «Опоры» это не только пароли: тексты дневника и ответы на тесты — данные о здоровье.
Rails.application.config.filter_parameters += [
  :passw, :email, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :cvv, :cvc,
  :journal_entry, :option_id, :display_name
]
