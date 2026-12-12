require "test_helper"

class NewAssessmentScoringTest < ActiveSupport::TestCase
  test "RAADS-R uses the printed reverse key and the four published subscale maxima" do
    assessment = Assessment.find_by!(slug: "raads-r")
    assert_equal 80, assessment.questions_count
    assert_equal 240, assessment.max_total_score
    assert_equal [ 0, 1, 2, 3 ], assessment.questions.find_by!(position: 62).options.pluck(:value)

    attempt = complete(assessment) { |question| question.options.first }
    assert_equal 189, attempt.total_score
    assert_equal [ 21, 42, 60, 117 ], attempt.scale_scores.pluck(:max_score).sort
    assert_nil attempt.score_band
  end

  test "AQ uses the ARC key for the numbered Russian form and five ten-item scales" do
    assessment = Assessment.find_by!(slug: "aq")
    assert_equal 50, assessment.questions_count
    assert_equal 50, assessment.max_total_score
    assert_equal [ 0, 0, 1, 1 ], assessment.questions.find_by!(position: 1).options.pluck(:value)
    assert_equal [ 1, 1, 0, 0 ], assessment.questions.find_by!(position: 2).options.pluck(:value)

    attempt = complete(assessment) { |question| question.options.first }
    assert_equal 24, attempt.total_score
    assert_equal [ 10 ] * 5, attempt.scale_scores.pluck(:max_score)
    assert_nil attempt.score_band
  end

  test "WHO-5 scales to 100 and applies the published threshold" do
    assessment = Assessment.find_by!(slug: "who-5")
    assert_equal 5, assessment.questions_count
    assert assessment.higher_is_better?

    attempt = complete(assessment) { |question| question.options.first }
    assert_equal 100, attempt.total_score
    assert_equal 100, attempt.max_score
    assert_equal 2, assessment.band_for(48).severity
    assert_equal 0, assessment.band_for(52).severity
  end

  private
    def complete(assessment)
      attempt = assessment.attempts.create!(visitor_token: "test-visitor")
      assessment.questions.includes(:options).each do |question|
        attempt.answer!(question, yield(question))
      end
      attempt.reload
    end
end
