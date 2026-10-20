require "test_helper"

# Проверка целостности сюжетов: из старта достижимы все сцены, у каждой не-концовки есть выход.
class StoryGraphTest < ActiveSupport::TestCase
  Story.find_each do |story|
    test "#{story.slug}: every node is reachable and every path can end" do
      nodes = story.nodes.includes(choices: :target_node).index_by(&:id)
      seen = Set[story.start_node.id]
      queue = [ story.start_node.id ]
      while (id = queue.shift)
        nodes[id].choices.each { |c| queue << c.target_node_id if seen.add?(c.target_node_id) }
      end

      unreachable = nodes.values.reject { |n| seen.include?(n.id) }.map(&:key)
      assert_empty unreachable, "недостижимые сцены: #{unreachable.join(", ")}"

      nodes.each_value do |node|
        assert(node.ending? || node.choices.any?, "сцена #{node.key} — тупик")
        # Хотя бы один выбор без требований: игрок никогда не застревает
        assert(node.ending? || node.choices.any? { |c| c.requirements.empty? }, "в сцене #{node.key} все выборы с требованиями")
      end
      assert nodes.values.any? { |n| n.ending_bright? }, "нет светлой концовки"
    end

    test "#{story.slug}: effects and requirements reference existing stats" do
      keys = story.stats.map(&:key)
      StoryChoice.joins(:node).where(story_nodes: { story_id: story.id }).find_each do |choice|
        assert_empty choice.effects.keys - keys, "#{choice.label}: неизвестная шкала в effects"
        assert_empty choice.requirements.keys - keys, "#{choice.label}: неизвестная шкала в requirements"
      end
    end
  end
end
