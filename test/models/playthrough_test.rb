require "test_helper"

class PlaythroughTest < ActiveSupport::TestCase
  setup do
    @story = Story.find_by!(slug: "metro")
    @playthrough = Playthrough.start!(@story, user: nil, visitor_token: "t")
  end

  test "starts at the start node with initial stats" do
    assert_equal "start", @playthrough.current_node.key
    assert_equal({ "panic" => 3, "energy" => 6 }, @playthrough.stats)
  end

  test "choice applies effects and moves to the target node" do
    choice = @playthrough.current_node.choices.find_by!(target_node: @story.nodes.find_by!(key: "check_pulse"))
    @playthrough.choose!(choice)

    assert_equal "check_pulse", @playthrough.current_node.key
    assert_equal 5, @playthrough.stats["panic"]
    assert_equal({ "panic" => 2 }, @playthrough.last_deltas)
    assert_equal 1, @playthrough.steps.count
  end

  test "stats are clamped to their range" do
    assert_equal({ "panic" => 10, "energy" => 0 }, @story.apply_effects({ "panic" => 9, "energy" => 1 }, { "panic" => 5, "energy" => -9 }))
  end

  test "rejects choices from another scene" do
    foreign = @story.nodes.find_by!(key: "wave").choices.first
    assert_raises(Playthrough::InvalidChoice) { @playthrough.choose!(foreign) }
  end

  test "rejects choices whose requirements are not met" do
    node = @story.nodes.find_by!(key: "wave")
    ask_help = node.choices.find { |c| c.requirements.key?("energy") && c.requirements["energy"]["min"] == 3 }
    @playthrough.update!(current_node: node, stats: { "panic" => 9, "energy" => 1 })

    assert_not ask_help.available_for?(@playthrough.stats)
    assert_match "Запас сил ≥ 3", ask_help.requirement_hint(@story.stats)
    assert_raises(Playthrough::InvalidChoice) { @playthrough.choose!(ask_help) }
  end

  test "reaching an ending finishes the playthrough" do
    node = @story.nodes.find_by!(key: "train_moves")
    @playthrough.update!(current_node: node)
    @playthrough.choose!(node.choices.find { |c| c.target_node.key == "end_home" })

    assert @playthrough.finished?
    assert @playthrough.finished_at
    assert_raises(Playthrough::InvalidChoice) { @playthrough.choose!(node.choices.first) }
  end

  test "intern mode records recognized distortions" do
    story = Story.find_by!(slug: "intern-anya")
    playthrough = Playthrough.start!(story, user: nil, visitor_token: "t")
    playthrough.choose!(playthrough.current_node.choices.find { |c| c.target_node.key == "explore" })
    playthrough.choose!(playthrough.current_node.choices.find { |c| c.cognitive_distortion&.key == "mind_reading" })

    assert_equal [ "mind_reading" ], playthrough.recognized_distortions.map(&:key)
  end
end
