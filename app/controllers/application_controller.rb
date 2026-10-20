class ApplicationController < ActionController::Base
  include Authentication
  include VisitorIdentity

  # Сайт должен работать «на любом тапке» — поэтому старые браузеры не блокируем.
  before_action :resume_session
  around_action :use_user_time_zone

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  rescue_from ActiveRecord::RecordNotFound do
    render "pages/not_found", status: :not_found
  end

  private
    def use_user_time_zone(&)
      Time.use_zone(current_user&.time_zone || Time.zone, &)
    end
end
