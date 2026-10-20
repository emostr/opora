class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("MAILER_FROM", "Опора <no-reply@oporaforyou.ru>")
  layout "mailer"
end
