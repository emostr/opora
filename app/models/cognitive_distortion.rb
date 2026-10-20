class CognitiveDistortion < ApplicationRecord
  has_many :story_choices, dependent: :nullify

  default_scope { order(:position) }

  validates :key, :name, :description, presence: true
  validates :key, uniqueness: true
end
