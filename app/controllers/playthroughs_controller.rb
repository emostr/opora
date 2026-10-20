class PlaythroughsController < ApplicationController
  allow_unauthenticated_access

  def create
    story = Story.published.find_by!(slug: params[:story_slug])
    playthrough = Playthrough.start!(story, user: current_user, visitor_token: current_user ? nil : ensure_visitor_token!)
    redirect_to playthrough_path(playthrough)
  end

  def show
    @playthrough = Playthrough.owned_by(current_user, visitor_token)
                              .includes(story: :stats, current_node: { choices: :target_node })
                              .find(params[:id])
  end
end
