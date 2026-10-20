class AssessmentAttempt < ApplicationRecord
  ANONYMOUS_RETENTION = 7.days

  belongs_to :assessment
  belongs_to :user, optional: true
  belongs_to :score_band, optional: true
  has_many :answers, class_name: "AttemptAnswer", dependent: :destroy
  has_many :scale_scores, -> { includes(:subscale).order("assessment_subscales.position") },
           class_name: "AttemptScaleScore", dependent: :destroy

  enum :status, { in_progress: 0, completed: 1 }

  scope :owned_by, ->(user, visitor_token) {
    user ? where(user: user) : where(user_id: nil, visitor_token: visitor_token.presence || "-")
  }
  scope :stale_anonymous, -> { where(user_id: nil).where(updated_at: ...ANONYMOUS_RETENTION.ago) }
  scope :chronological, -> { order(:completed_at) }

  def current_question
    assessment.questions.includes(:options).find { |q| q.position == current_position }
  end

  def answer_for(question)
    answers.find { |a| a.assessment_question_id == question.id }
  end

  def progress_percent
    ((current_position - 1) * 100.0 / assessment.questions_count).round
  end

  def first_question?
    current_position == assessment.questions.minimum(:position)
  end

  # Сохраняет ответ и переводит на следующий вопрос. Возвращает true, если ответ тревожный.
  def answer!(question, option)
    raise ArgumentError, "Вариант не относится к вопросу" unless option.assessment_question_id == question.id

    transaction do
      answer = answers.find_or_initialize_by(question: question)
      answer.update!(option: option, value: option.value)

      next_question = assessment.questions.where("position > ?", question.position).first
      next_question ? update!(current_position: next_question.position) : AssessmentScorer.new(self).call
    end

    question.alarming?(option.value)
  end

  def step_back!
    previous = assessment.questions.where("position < ?", current_position).last
    update!(current_position: previous.position) if previous && in_progress?
  end

  def percent = max_score.to_i.zero? ? 0 : (total_score * 100.0 / max_score).round
end
