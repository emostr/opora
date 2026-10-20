class AssessmentQuestion < ApplicationRecord
  belongs_to :assessment
  belongs_to :subscale, class_name: "AssessmentSubscale", foreign_key: :assessment_subscale_id, optional: true
  has_many :options, -> { order(:position) }, class_name: "AssessmentOption", dependent: :destroy

  validates :position, :prompt, presence: true

  def max_value = options.map(&:value).max.to_i

  def alarming?(value)
    alert_threshold.present? && value >= alert_threshold
  end
end
