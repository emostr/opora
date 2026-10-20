require "test_helper"

class GameFlowTest < ActionDispatch::IntegrationTest
  TURBO = { "Accept" => "text/vnd.turbo-stream.html, text/html" }.freeze

  test "a choice redraws the game screen via turbo stream" do
    post story_playthroughs_path("metro")
    playthrough = Playthrough.last
    follow_redirect!
    assert_select "#game"

    choice = playthrough.current_node.choices.first
    post playthrough_choices_path(playthrough), params: { choice_id: choice.id }, headers: TURBO

    assert_response :success
    assert_match 'turbo-stream action="replace" target="game"', response.body
    assert_match choice.feedback, response.body
    assert_equal choice.target_node, playthrough.reload.current_node
  end

  test "double tap on a choice makes only one move" do
    post story_playthroughs_path("metro")
    playthrough = Playthrough.last
    choice = playthrough.current_node.choices.first
    2.times { post playthrough_choices_path(playthrough), params: { choice_id: choice.id }, headers: TURBO }

    assert_response :success
    assert_equal 1, playthrough.reload.steps_count
  end

  test "locked choice is rendered disabled with a hint" do
    post story_playthroughs_path("metro")
    playthrough = Playthrough.last
    playthrough.update!(current_node: playthrough.story.nodes.find_by!(key: "wave"), stats: { "panic" => 9, "energy" => 1 })

    get playthrough_path(playthrough)
    assert_select "[aria-disabled=true]", minimum: 2
    assert_match "Сейчас недоступно", response.body
  end

  test "ending shows the recap" do
    post story_playthroughs_path("metro")
    playthrough = Playthrough.last
    node = playthrough.story.nodes.find_by!(key: "train_moves")
    playthrough.update!(current_node: node)
    choice = node.choices.find { |c| c.target_node.key == "end_home" }

    post playthrough_choices_path(playthrough), params: { choice_id: choice.id }, headers: TURBO
    assert_match "Разбор пути", response.body
    assert_match "Безопасная клетка", response.body
  end
end
