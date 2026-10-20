# Страницы с расшифрованными данными не должны оседать ни в кеше браузера, ни в кеше Turbo.
module PrivatePages
  extend ActiveSupport::Concern

  included do
    before_action { response.headers["Cache-Control"] = "no-store" }
  end

  private
    # Выход и удаление аккаунта: браузер стирает ключи дневника из IndexedDB
    def clear_browser_storage
      response.headers["Clear-Site-Data"] = '"storage"'
    end
end
