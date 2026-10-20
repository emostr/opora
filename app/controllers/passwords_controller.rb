class PasswordsController < ApplicationController
  allow_unauthenticated_access
  before_action :set_user_by_token, only: %i[ edit update ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_password_path, alert: "Слишком много попыток. Попробуйте через пару минут." }

  def new
  end

  def create
    if user = User.find_by(email_address: params[:email_address])
      PasswordsMailer.reset(user).deliver_later
    end

    redirect_to new_session_path, notice: "Если такой адрес зарегистрирован, мы отправили на него инструкцию."
  end

  def edit
  end

  def update
    if @user.update(params.permit(:password, :password_confirmation))
      @user.sessions.destroy_all
      notice = "Пароль обновлён. Войдите с новым паролем."
      notice += " Чтобы открыть дневник, понадобится ключ восстановления: старые записи зашифрованы прежним паролем." if @user.diary_key
      redirect_to new_session_path, notice: notice
    else
      redirect_to edit_password_path(params[:token]), alert: "Пароли не совпадают или слишком короткие (минимум 8 символов)."
    end
  end

  private
    def set_user_by_token
      @user = User.find_by_password_reset_token!(params[:token])
    rescue ActiveSupport::MessageVerifier::InvalidSignature
      redirect_to new_password_path, alert: "Ссылка для сброса пароля недействительна или устарела."
    end
end
