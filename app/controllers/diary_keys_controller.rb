# Ключ дневника: создаётся и разворачивается только в браузере, сервер хранит его завёрнутым.
# Пароль проверяется на сервере (как при входе), чтобы ключ не оказался завёрнут паролем с опечаткой.
class DiaryKeysController < ApplicationController
  include PrivatePages

  rate_limit to: 10, within: 3.minutes, only: %i[create update destroy],
             with: -> { render json: { error: "Слишком много попыток. Подождите пару минут." }, status: :too_many_requests }

  before_action :verify_password, only: %i[create update]

  def new
    redirect_to journal_entries_path if current_user.diary_key
  end

  def create
    return render(json: { error: "Ключ дневника уже создан." }, status: :conflict) if current_user.diary_key

    key = current_user.create_diary_key(key_params)
    if key.persisted?
      render json: { vault_id: key.id }, status: :created
    else
      render json: { error: key.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  # После входа по ключу восстановления браузер заново заворачивает ключ текущим паролем
  def update
    key = current_user.diary_key or return head(:not_found)

    if key.update(key_params.slice(:password_salt, :password_wrapped_key, :kdf_iterations))
      render json: { vault_id: key.id }
    else
      render json: { error: key.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  # Крайний случай: забыты и пароль, и ключ восстановления. Стираем ключ и все записи — начать заново.
  def destroy
    unless current_user.authenticate(params[:current_password].to_s)
      return redirect_to journal_entries_path, alert: "Неверный пароль — дневник не тронут."
    end

    DiaryKey.transaction do
      current_user.journal_entries.delete_all
      current_user.diary_key&.destroy!
    end
    clear_browser_storage
    redirect_to new_diary_key_path, notice: "Дневник очищен. Создайте новый ключ.", status: :see_other
  end

  private
    def key_params
      params.expect(diary_key: %i[password_salt password_wrapped_key recovery_salt recovery_wrapped_key kdf_iterations])
    end

    def verify_password
      return if current_user.authenticate(params[:current_password].to_s)

      render json: { error: "Пароль не подошёл. Введите пароль, с которым вы входите в аккаунт." }, status: :unprocessable_entity
    end
end
