class AssessmentSubscale < ApplicationRecord
  belongs_to :assessment
  has_many :questions, class_name: "AssessmentQuestion", dependent: :nullify
  has_many :score_bands, dependent: :destroy

  validates :key, :title, presence: true
end
