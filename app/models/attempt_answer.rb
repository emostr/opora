class AttemptAnswer < ApplicationRecord
  belongs_to :attempt, class_name: "AssessmentAttempt", foreign_key: :assessment_attempt_id
  belongs_to :question, class_name: "AssessmentQuestion", foreign_key: :assessment_question_id
  belongs_to :option, class_name: "AssessmentOption", foreign_key: :assessment_option_id

  validates :value, presence: true
end
