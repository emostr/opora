class Assessment < ApplicationRecord
  has_many :subscales, -> { order(:position) }, class_name: "AssessmentSubscale", dependent: :destroy
  has_many :questions, -> { order(:position) }, class_name: "AssessmentQuestion", dependent: :destroy
  has_many :score_bands, dependent: :destroy
  has_many :attempts, class_name: "AssessmentAttempt", dependent: :destroy

  scope :published, -> { where(published: true).order(:position) }

  validates :slug, :title, :short_name, :description, :instructions, presence: true
  validates :slug, uniqueness: true
  validates :primary_scale, inclusion: { in: %w[total subscales] }
  validates :score_direction, inclusion: { in: %w[lower_is_better higher_is_better descriptive] }

  def to_param = slug

  def questions_count
    @questions_count ||= questions.size
  end

  def max_total_score
    questions.includes(:options).sum { |q| q.max_value } + score_offset
  end

  def total_bands
    score_bands.select { |b| b.assessment_subscale_id.nil? }.sort_by(&:min_score)
  end

  def band_for(score, subscale: nil)
    score_bands.find { |b| b.assessment_subscale_id == subscale&.id && score.between?(b.min_score, b.max_score) }
  end

  def scored_by_subscales? = primary_scale == "subscales"

  def descriptive? = score_direction == "descriptive"

  def higher_is_better? = score_direction == "higher_is_better"
end
