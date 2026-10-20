class ScoreBand < ApplicationRecord
  belongs_to :assessment
  belongs_to :subscale, class_name: "AssessmentSubscale", foreign_key: :assessment_subscale_id, optional: true

  SEVERITY_TONES = %w[calm mild moderate high severe].freeze

  validates :label, :min_score, :max_score, presence: true
  validates :severity, inclusion: { in: 0..4 }

  def tone = SEVERITY_TONES.fetch(severity, "moderate")
end
