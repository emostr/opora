class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[ new create ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Слишком много попыток. Попробуйте через пару минут." }

  def new
  end

  def create
    if user = User.authenticate_by(params.permit(:email_address, :password))
      start_new_session_for user
      redirect_to after_authentication_url
    else
      redirect_to new_session_path, alert: "Неверная почта или пароль."
    end
  end

  def destroy
    terminate_session
    response.headers["Clear-Site-Data"] = '"storage"' # стираем ключи дневника на этом устройстве
    redirect_to root_path, notice: "Вы вышли из аккаунта.", status: :see_other
  end
end
