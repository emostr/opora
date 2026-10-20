# Анонимный посетитель получает случайный токен в подписанной cookie.
# По нему находятся его незавершённые тесты и игры; после входа записи переходят в аккаунт.
module VisitorIdentity
  extend ActiveSupport::Concern

  included do
    helper_method :current_user
  end

  private
    def current_user = Current.user

    def visitor_token
      cookies.signed[:visitor_token]
    end

    def ensure_visitor_token!
      visitor_token || SecureRandom.urlsafe_base64(24).tap do |token|
        cookies.signed.permanent[:visitor_token] = { value: token, httponly: true, same_site: :lax }
      end
    end
end
