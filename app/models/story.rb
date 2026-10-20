class Story < ApplicationRecord
  has_many :stats, -> { order(:position) }, class_name: "StoryStat", dependent: :destroy
  has_many :nodes, class_name: "StoryNode", dependent: :destroy
  has_many :playthroughs, dependent: :destroy

  enum :mode, { empathy: 0, intern: 1 }

  scope :published, -> { where(published: true).order(:position) }

  validates :slug, :title, :condition, :summary, :start_node_key, presence: true
  validates :slug, uniqueness: true

  MODE_TITLES = { "empathy" => "Шаг в чужие ботинки", "intern" => "Интерн-психотерапевт" }.freeze

  def to_param = slug
  def mode_title = MODE_TITLES[mode]

  def start_node
    nodes.find_by!(key: start_node_key)
  end

  def initial_stats
    stats.to_h { |s| [ s.key, s.initial_value ] }
  end

  # Применяет эффекты выбора к шкалам, удерживая значения в допустимых пределах.
  def apply_effects(current, effects)
    stats.each_with_object(current.dup) do |stat, result|
      delta = effects[stat.key].to_i
      result[stat.key] = (result[stat.key].to_i + delta).clamp(stat.min_value, stat.max_value)
    end
  end
end
