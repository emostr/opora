require "test_helper"

class PurgeAnonymousDataJobTest < ActiveJob::TestCase
  test "removes only stale anonymous records" do
    gad7 = Assessment.find_by!(slug: "gad-7")
    stale = travel_to(8.days.ago) { answer_all!(gad7.attempts.create!(visitor_token: "old")) }
    fresh = gad7.attempts.create!(visitor_token: "new")
    owned = travel_to(30.days.ago) { gad7.attempts.create!(user: users(:one)) }
    old_game = travel_to(8.days.ago) { Playthrough.start!(Story.find_by!(slug: "gad"), user: nil, visitor_token: "old") }

    PurgeAnonymousDataJob.perform_now

    assert_not AssessmentAttempt.exists?(stale.id)
    assert_equal 0, AttemptAnswer.where(assessment_attempt_id: stale.id).count
    assert AssessmentAttempt.exists?(fresh.id)
    assert AssessmentAttempt.exists?(owned.id)
    assert_not Playthrough.exists?(old_game.id)
  end
end
