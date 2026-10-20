class AccountsController < ApplicationController
  def edit
  end

  def update
    if current_user.update(params.expect(user: %i[display_name time_zone]))
      redirect_to cabinet_path, notice: "Настройки сохранены."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # Право на забвение: удаляем аккаунт и все связанные данные без следа.
  def destroy
    unless current_user.authenticate(params[:password].to_s)
      return redirect_to edit_account_path, alert: "Неверный пароль — аккаунт не удалён."
    end

    user = current_user
    terminate_session
    user.destroy!
    response.headers["Clear-Site-Data"] = '"storage"'
    redirect_to root_path, notice: "Аккаунт и все ваши данные удалены. Берегите себя.", status: :see_other
  end
end
