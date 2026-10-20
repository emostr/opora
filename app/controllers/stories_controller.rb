class StoriesController < ApplicationController
  allow_unauthenticated_access

  def index
    @stories = Story.published.group_by(&:mode)
    @finished = Playthrough.owned_by(current_user, visitor_token).finished.distinct.pluck(:story_id)
  end

  def show
    @story = Story.published.includes(:stats).find_by!(slug: params[:slug])
    @current = Playthrough.owned_by(current_user, visitor_token).playing.where(story: @story).order(updated_at: :desc).first
  end
end
