class AssessmentOption < ApplicationRecord
  belongs_to :question, class_name: "AssessmentQuestion", foreign_key: :assessment_question_id

  validates :label, :value, :position, presence: true
end
