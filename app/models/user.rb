class User < ApplicationRecord
  has_secure_password reset_token: false
  has_many :sessions, dependent: :destroy
  has_many :assessment_attempts, dependent: :destroy
  has_many :playthroughs, dependent: :destroy
  has_many :journal_entries, dependent: :destroy
  has_one :diary_key, dependent: :destroy

  # Детерминированное шифрование: адрес не читается в файле БД, но по нему можно искать при входе.
  encrypts :email_address, deterministic: true, downcase: true
  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :display_name, length: { maximum: 40 }
  validates :time_zone, inclusion: { in: ->(_) { TIME_ZONES } }

  # Часовые пояса России и соседних стран — по идентификатору tzinfo
  TIME_ZONES = ActiveSupport::TimeZone.all.map { |z| z.tzinfo.identifier }
                                      .select { |id| id.start_with?("Europe/", "Asia/") }.uniq.freeze

  def self.time_zone_options
    ActiveSupport::TimeZone.all.uniq { |z| z.tzinfo.identifier }
                           .select { |z| TIME_ZONES.include?(z.tzinfo.identifier) }
                           .map { |z| [ z.to_s, z.tzinfo.identifier ] }
  end

  def greeting_name
    display_name.presence || "друг"
  end

  # Анонимные прохождения (по токену посетителя) переходят в аккаунт после входа.
  def claim_visitor_records!(visitor_token)
    return if visitor_token.blank?

    AssessmentAttempt.where(user_id: nil, visitor_token: visitor_token).update_all(user_id: id, visitor_token: nil)
    Playthrough.where(user_id: nil, visitor_token: visitor_token).update_all(user_id: id, visitor_token: nil)
  end
end
