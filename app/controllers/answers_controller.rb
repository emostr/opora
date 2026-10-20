# Каждый ответ сохраняется на сервере сразу — карточка заменяется следующей через Turbo Stream.
class AnswersController < ApplicationController
  allow_unauthenticated_access

  def create
    @attempt = AssessmentAttempt.owned_by(current_user, visitor_token).in_progress
                                .includes(assessment: { questions: :options }).find(params[:attempt_id])
    question = @attempt.current_question
    option = question.options.find { |o| o.id == params[:option_id].to_i }

    # Двойной тап или устаревшая карточка: ответ относится не к текущему вопросу — просто показываем актуальную
    return render_card if option.nil?

    alarm = @attempt.answer!(question, option)
    return redirect_to(result_attempt_path(@attempt), status: :see_other) if @attempt.completed?

    render_card(alarm: alarm)
  end

  private
    def render_card(alarm: false)
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace("question_card", partial: "attempts/card",
                                                    locals: { attempt: @attempt, question: @attempt.current_question, alarm: alarm })
        end
        format.html { redirect_to attempt_path(@attempt, alarm: (1 if alarm)), status: :see_other }
      end
    end
end
