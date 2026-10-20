class AttemptScaleScore < ApplicationRecord
  belongs_to :attempt, class_name: "AssessmentAttempt", foreign_key: :assessment_attempt_id
  belongs_to :subscale, class_name: "AssessmentSubscale", foreign_key: :assessment_subscale_id
  belongs_to :score_band, optional: true

  def percent = max_score.zero? ? 0 : (score * 100.0 / max_score).round
end
