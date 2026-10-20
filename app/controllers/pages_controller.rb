class PagesController < ApplicationController
  allow_unauthenticated_access

  def home
    @assessments = Assessment.published.includes(:questions)
    @stories = Story.published.limit(3)
  end

  def about
  end
end
