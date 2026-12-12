require "test_helper"

class ScreeningFlowTest < ActionDispatch::IntegrationTest
  TURBO = { "Accept" => "text/vnd.turbo-stream.html, text/html" }.freeze

  test "anonymous visitor passes GAD-7 card by card and sees subscale results" do
    get assessment_path("gad-7")
    assert_response :success

    post assessment_attempts_path("gad-7")
    attempt = AssessmentAttempt.last
    assert_redirected_to attempt_path(attempt)
    assert attempt.visitor_token.present?
    follow_redirect!
    assert_select "#question_card h1", "Вы нервничали, тревожились или были «на взводе»"

    6.times do
      question = attempt.reload.current_question
      post attempt_answers_path(attempt), params: { option_id: question.options.first.id }, headers: TURBO
      assert_response :success
      assert_equal "text/vnd.turbo-stream.html", response.media_type
      assert_match 'turbo-stream action="replace" target="question_card"', response.body
    end

    last = attempt.reload.current_question
    post attempt_answers_path(attempt), params: { option_id: last.options.first.id }, headers: TURBO
    assert_redirected_to result_attempt_path(attempt)
    follow_redirect!
    assert_select "h2", "Разбивка по субшкалам"
    assert_select "h3", "Беспокойство (когнитивная тревога)"
    assert_select "h3", "Напряжение (телесные проявления)"
  end

  test "back button returns the previous card" do
    post assessment_attempts_path("oci-r")
    attempt = AssessmentAttempt.last
    post attempt_answers_path(attempt), params: { option_id: attempt.current_question.options.first.id }, headers: TURBO
    patch back_attempt_path(attempt), headers: TURBO

    assert_match "Я накопил(а) так много вещей, что они мне мешают", response.body
    assert_equal 1, attempt.reload.current_position
  end

  test "AQ links to the Russian form and scores all statements without a diagnostic label" do
    assessment = Assessment.find_by!(slug: "aq")

    get assessment_path(assessment)
    assert_response :success
    assert_select "main a[href=?][target=_blank]", assessment.form_url

    post assessment_attempts_path(assessment)
    attempt = assessment.attempts.last
    follow_redirect!
    assert_select "main a[href=?][target=_blank]", assessment.form_url
    assert_select "#question_card h1", "Утверждение №1 в бланке"

    assessment.questions.includes(:options).each do |question|
      post attempt_answers_path(attempt), params: { option_id: question.options.first.id }, headers: TURBO
    end

    assert_redirected_to result_attempt_path(attempt)
    follow_redirect!
    assert_select "main h3", 5
    assert_select "main p", text: "из 50 баллов"
    assert_equal 24, attempt.reload.total_score
    assert_nil attempt.score_band
  end

  test "alarming last PHQ-9 answer leads to a result with the crisis notice" do
    post assessment_attempts_path("phq-9")
    attempt = AssessmentAttempt.last
    8.times { post attempt_answers_path(attempt), params: { option_id: attempt.reload.current_question.options.first.id }, headers: TURBO }
    post attempt_answers_path(attempt), params: { option_id: attempt.reload.current_question.options.second.id }, headers: TURBO

    assert_redirected_to result_attempt_path(attempt)
    follow_redirect!
    assert_select "[role=alert]", text: /8-800-2000-122/
  end

  test "alarming answer in the middle shows crisis notice in the next card" do
    assessment = Assessment.find_by!(slug: "phq-9")
    assessment.questions.find_by!(position: 2).update!(alert_threshold: 1)
    post assessment_attempts_path("phq-9")
    attempt = AssessmentAttempt.last
    attempt.update!(current_position: 2)
    post attempt_answers_path(attempt), params: { option_id: attempt.current_question.options.second.id }, headers: TURBO

    assert_match "8-800-2000-122", response.body
  end

  test "another visitor cannot see someone's attempt" do
    attempt = Assessment.find_by!(slug: "gad-7").attempts.create!(visitor_token: "someone-else")
    get attempt_path(attempt)
    assert_response :not_found
  end

  test "double tap on a stale card is ignored and returns the current card" do
    post assessment_attempts_path("gad-7")
    attempt = AssessmentAttempt.last
    first_option = attempt.current_question.options.first
    post attempt_answers_path(attempt), params: { option_id: first_option.id }, headers: TURBO
    post attempt_answers_path(attempt), params: { option_id: first_option.id }, headers: TURBO

    assert_response :success
    assert_match 'target="question_card"', response.body
    assert_equal 2, attempt.reload.current_position
    assert_equal 1, attempt.answers.count
  end

  test "option from another test does not change the attempt" do
    post assessment_attempts_path("gad-7")
    attempt = AssessmentAttempt.last
    foreign = Assessment.find_by!(slug: "phq-9").questions.first.options.first
    post attempt_answers_path(attempt), params: { option_id: foreign.id }, headers: TURBO

    assert_response :success
    assert_equal 0, attempt.answers.count
  end

  test "signed in user sees monthly progress" do
    user = users(:one)
    sign_in_as user
    assessment = Assessment.find_by!(slug: "phq-9")
    travel_to 2.months.ago do
      answer_all!(assessment.attempts.create!(user: user), pick: :last)
    end
    answer_all!(assessment.attempts.create!(user: user))

    get progress_assessment_path("phq-9")
    assert_response :success
    assert_select "svg[role=img]"
    assert_match "Лучше на 27", response.body
  end

  test "progress requires an account" do
    get progress_assessment_path("phq-9")
    assert_redirected_to new_session_path
  end
end
