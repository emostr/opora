class AttemptsController < ApplicationController
  allow_unauthenticated_access
  before_action :set_attempt, except: :create

  def create
    assessment = Assessment.published.find_by!(slug: params[:assessment_slug])
    attempt = assessment.attempts.create!(user: current_user, visitor_token: current_user ? nil : ensure_visitor_token!)
    redirect_to attempt_path(attempt)
  end

  def show
    return redirect_to result_attempt_path(@attempt) if @attempt.completed?

    @question = @attempt.current_question
  end

  def back
    @attempt.step_back!
    respond_to do |format|
      format.turbo_stream { render_card }
      format.html { redirect_to attempt_path(@attempt) }
    end
  end

  def result
    return redirect_to attempt_path(@attempt) unless @attempt.completed?

    @scale_scores = @attempt.scale_scores.includes(:score_band)
    @previous = previous_attempt
    @crisis_lines = CrisisLine.active.limit(3) if @attempt.flagged?
  end

  private
    def set_attempt
      @attempt = AssessmentAttempt.owned_by(current_user, visitor_token)
                                  .includes(assessment: [ :subscales, :score_bands, { questions: :options } ])
                                  .find(params[:id])
    end

    def previous_attempt
      return unless current_user

      current_user.assessment_attempts.completed.where(assessment: @attempt.assessment)
                  .where(completed_at: ...@attempt.completed_at).order(:completed_at).last
    end

    def render_card(alarm: false)
      render turbo_stream: turbo_stream.replace("question_card", partial: "attempts/card",
                                                locals: { attempt: @attempt, question: @attempt.current_question, alarm: alarm })
    end
end
