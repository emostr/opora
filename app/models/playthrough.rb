class Playthrough < ApplicationRecord
  belongs_to :story
  belongs_to :user, optional: true
  belongs_to :current_node, class_name: "StoryNode"
  has_many :steps, -> { order(:position) }, class_name: "PlaythroughStep", dependent: :destroy

  enum :status, { playing: 0, finished: 1 }

  scope :owned_by, ->(user, visitor_token) {
    user ? where(user: user) : where(user_id: nil, visitor_token: visitor_token.presence || "-")
  }
  scope :stale_anonymous, -> { where(user_id: nil).where(updated_at: ...AssessmentAttempt::ANONYMOUS_RETENTION.ago) }

  class InvalidChoice < StandardError; end

  def self.start!(story, user:, visitor_token:)
    create!(
      story: story,
      user: user,
      visitor_token: user ? nil : visitor_token,
      current_node: story.start_node,
      stats: story.initial_stats
    )
  end

  def choose!(choice)
    raise InvalidChoice, "Игра уже завершена" unless playing?
    raise InvalidChoice, "Этот выбор не из текущей сцены" unless choice.story_node_id == current_node_id
    raise InvalidChoice, "Этот выбор сейчас недоступен" unless choice.available_for?(stats)

    new_stats = story.apply_effects(stats, choice.effects)
    transaction do
      steps.create!(story_node: current_node, story_choice: choice, stats_after: new_stats, position: steps_count + 1)
      self.stats = new_stats
      self.current_node = choice.target_node
      self.steps_count += 1
      if current_node.ending?
        self.status = :finished
        self.finished_at = Time.current
      end
      save!
    end
  end

  # Изменения шкал в последнем ходе — для анимации «+2 паники».
  def last_deltas
    last, before = steps.last(2).reverse
    return {} unless last

    previous = before&.stats_after || story.initial_stats
    last.stats_after.to_h { |k, v| [ k, v.to_i - previous[k].to_i ] }.reject { |_, d| d.zero? }
  end

  def choice_summary
    steps.includes(:story_choice).map(&:story_choice).group_by(&:quality).transform_values(&:size)
  end

  def recognized_distortions
    CognitiveDistortion.where(id: steps.joins(:story_choice).select("story_choices.cognitive_distortion_id"))
  end
end
