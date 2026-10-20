class StoryChoice < ApplicationRecord
  belongs_to :node, class_name: "StoryNode", foreign_key: :story_node_id
  belongs_to :target_node, class_name: "StoryNode"
  belongs_to :cognitive_distortion, optional: true

  enum :quality, { helpful: 0, neutral: 1, harmful: 2 }

  validates :label, presence: true

  def available_for?(stats)
    requirements.all? do |key, rule|
      value = stats[key].to_i
      (rule["min"].nil? || value >= rule["min"]) && (rule["max"].nil? || value <= rule["max"])
    end
  end

  # «Не хватает сил: нужно Запас сил ≥ 3»
  def requirement_hint(story_stats)
    requirements.filter_map do |key, rule|
      stat = story_stats.find { |s| s.key == key } or next
      parts = []
      parts << "#{stat.label} ≥ #{rule["min"]}" if rule["min"]
      parts << "#{stat.label} ≤ #{rule["max"]}" if rule["max"]
      parts.join(", ")
    end.join("; ")
  end
end
