class StoryNode < ApplicationRecord
  belongs_to :story
  has_many :choices, -> { order(:position) }, class_name: "StoryChoice", dependent: :destroy
  has_many :incoming_choices, class_name: "StoryChoice", foreign_key: :target_node_id, dependent: :destroy

  enum :ending_kind, { bright: 0, neutral: 1, hard: 2 }, prefix: :ending

  validates :key, :body, presence: true

  def ending? = ending_kind.present?

  def paragraphs
    body.split(/\n{2,}/).map(&:strip).reject(&:blank?)
  end
end
