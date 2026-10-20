class PlaythroughStep < ApplicationRecord
  belongs_to :playthrough
  belongs_to :story_node
  belongs_to :story_choice
end
