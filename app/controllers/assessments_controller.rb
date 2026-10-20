class AssessmentsController < ApplicationController
  allow_unauthenticated_access only: %i[index show]
  before_action :set_assessment, only: %i[show progress]

  def index
    @assessments = Assessment.published.includes(:questions, :subscales)
    @last_results = owned_attempts.completed.where(assessment: @assessments)
                                  .order(:completed_at).includes(:score_band).index_by(&:assessment_id)
  end

  def show
    @in_progress = owned_attempts.in_progress.where(assessment: @assessment).order(updated_at: :desc).first
    @completed_count = owned_attempts.completed.where(assessment: @assessment).count
  end

  # Динамика по месяцам — только для зарегистрированных
  def progress
    @attempts = current_user.assessment_attempts.completed.where(assessment: @assessment)
                            .chronological.includes(:score_band, scale_scores: :score_band)
    @monthly = MonthlyProgress.new(@assessment, @attempts)
  end

  private
    def set_assessment
      @assessment = Assessment.published.includes(:subscales, :score_bands).find_by!(slug: params[:slug])
    end

    def owned_attempts
      AssessmentAttempt.owned_by(current_user, visitor_token)
    end
end
