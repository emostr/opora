class DashboardController < ApplicationController
  include PrivatePages

  def show
    @latest_results = current_user.assessment_attempts.completed.includes(:assessment, :score_band, scale_scores: :score_band)
                                  .order(completed_at: :desc).to_a.uniq(&:assessment_id)
    @entries = current_user.journal_entries.recent_first.limit(3)
    @mood_points = current_user.journal_entries.where(entry_on: 30.days.ago.to_date..).where.not(mood: nil)
                               .group(:entry_on).average(:mood).sort.to_h
    @playthroughs = current_user.playthroughs.includes(:story, :current_node).order(updated_at: :desc).limit(5)
  end
end
