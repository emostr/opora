require "test_helper"

# Полный обход реально достижимых состояний (сцена + значения шкал) с учётом требований выборов.
# Ловит то, что не видно по графу: тупики «не хватает сил», недостижимые концовки и мёртвые выборы.
class StoryPlayabilityTest < ActiveSupport::TestCase
  # Выборы, которые намеренно никогда не открываются: они показывают, чего человек в этом состоянии сделать не может
  ILLUSTRATIVE = {
    "grey-morning" => [ "Встать, принять душ, позавтракать и бодро ответить Саше" ]
  }.freeze

  Story.find_each do |story|
    test "#{story.slug}: every reachable state is playable and a bright ending is reachable" do
      nodes = story.nodes.includes(choices: :target_node).index_by(&:id)
      start = [ story.start_node.id, story.initial_stats ]
      seen = Set[start]
      queue = [ start ]
      used_choices = Set.new
      endings = Set.new

      while (state = queue.shift)
        node_id, stats = state
        node = nodes.fetch(node_id)
        if node.ending?
          endings << node.ending_kind
          next
        end

        available = node.choices.select { |c| c.available_for?(stats) }
        assert available.any?, "#{story.slug}: в сцене «#{node.key}» при #{stats} нет доступных выборов"
        available.each do |choice|
          used_choices << choice.id
          next_state = [ choice.target_node_id, story.apply_effects(stats, choice.effects) ]
          queue << next_state if seen.add?(next_state)
        end
        assert seen.size < 50_000, "#{story.slug}: подозрительно много состояний — нет ли бесконечного роста?"
      end

      assert_includes endings, "bright", "#{story.slug}: светлая концовка недостижима при реальной игре"
      dead = StoryChoice.joins(:node).where(story_nodes: { story_id: story.id }).where.not(id: used_choices.to_a)
                        .where.not(label: ILLUSTRATIVE.fetch(story.slug, []))
      assert_empty dead.map { |c| "#{c.node.key} → #{c.label}" }, "#{story.slug}: выборы, недоступные ни на одном пути"
    end
  end
end
