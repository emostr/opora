# Подсчёт результатов: общий балл, баллы по клиническим субшкалам и их интерпретация.
class AssessmentScorer
  def initialize(attempt)
    @attempt = attempt
    @assessment = attempt.assessment
  end

  def call
    answers = @attempt.answers.reload.includes(:question).index_by(&:assessment_question_id)
    questions = @assessment.questions.includes(:options).to_a
    raise ActiveRecord::RecordInvalid.new(@attempt), "Есть вопросы без ответа" if answers.size < questions.size

    @attempt.transaction do
      @attempt.scale_scores.delete_all
      @assessment.subscales.each do |subscale|
        scale_questions = questions.select { |q| q.assessment_subscale_id == subscale.id }
        score = scale_questions.sum { |q| answers[q.id].value }
        @attempt.scale_scores.create!(
          subscale: subscale,
          score: score,
          max_score: scale_questions.sum(&:max_value),
          score_band: @assessment.band_for(score, subscale: subscale)
        )
      end

      total = questions.sum { |q| answers[q.id].value } + @assessment.score_offset
      @attempt.update!(
        status: :completed,
        completed_at: Time.current,
        total_score: total,
        max_score: questions.sum(&:max_value) + @assessment.score_offset,
        score_band: @assessment.band_for(total),
        flagged: questions.any? { |q| q.alarming?(answers[q.id].value) }
      )
    end
    @attempt
  end
end
