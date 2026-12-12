require "test_helper"

class AssessmentScorerTest < ActiveSupport::TestCase
  test "PHQ-9: minimum answers give zero and the mildest band" do
    attempt = answer_all!(Assessment.find_by!(slug: "phq-9").attempts.create!(visitor_token: "t"))

    assert attempt.completed?
    assert_equal 0, attempt.total_score
    assert_equal 27, attempt.max_score
    assert_equal "Минимальные симптомы", attempt.score_band.label
    assert_not attempt.flagged?
    assert_equal [ 0, 0 ], attempt.scale_scores.map(&:score)
  end

  test "PHQ-9: maximum answers give severe band, subscale split and safety flag" do
    attempt = answer_all!(Assessment.find_by!(slug: "phq-9").attempts.create!(visitor_token: "t"), pick: :last)

    assert_equal 27, attempt.total_score
    assert_equal "Тяжёлая депрессия", attempt.score_band.label
    assert attempt.flagged?, "пункт о мыслях о смерти должен поднимать флаг"
    scores = attempt.scale_scores.to_h { |s| [ s.subscale.key, [ s.score, s.max_score ] ] }
    assert_equal({ "cognitive" => [ 15, 15 ], "somatic" => [ 12, 12 ] }, scores)
  end

  test "answer! reports an alarming answer immediately" do
    assessment = Assessment.find_by!(slug: "phq-9")
    attempt = assessment.attempts.create!(visitor_token: "t")
    assessment.questions.includes(:options).first(8).each { |q| assert_not attempt.answer!(q, q.options.first) }
    question = assessment.questions.find_by!(position: 9)

    assert attempt.answer!(question, question.options.second)
    assert attempt.reload.completed?
    assert attempt.flagged?
  end

  test "GAD-7 splits worry from bodily tension" do
    assessment = Assessment.find_by!(slug: "gad-7")
    attempt = assessment.attempts.create!(visitor_token: "t")
    assessment.questions.includes(:options, :subscale).each do |q|
      option = q.subscale.key == "worry" ? q.options.max_by(&:value) : q.options.min_by(&:value)
      attempt.answer!(q, option)
    end
    attempt.reload

    scores = attempt.scale_scores.to_h { |s| [ s.subscale.key, s.score ] }
    assert_equal({ "worry" => 9, "tension" => 0 }, scores)
    assert_equal "Лёгкая тревога", attempt.score_band.label
  end

  test "OCI-R has six symptom subscales of 0..12" do
    attempt = answer_all!(Assessment.find_by!(slug: "oci-r").attempts.create!(visitor_token: "t"), pick: :last)

    assert_equal 72, attempt.total_score
    assert_equal 6, attempt.scale_scores.size
    assert attempt.scale_scores.all? { |s| s.score == 12 && s.max_score == 12 }
    assert_equal "Значительно выше порогового уровня", attempt.score_band.label
  end

  test "PSS-10 scores reversed items correctly" do
    # «Очень часто» на всё: прямые пункты дают 4, обратные (уверенность, контроль) — 0
    attempt = answer_all!(Assessment.find_by!(slug: "pss-10").attempts.create!(visitor_token: "t"), pick: :last)

    assert_equal 24, attempt.total_score
    assert_equal 40, attempt.max_score
    scores = attempt.scale_scores.to_h { |s| [ s.subscale.key, s.score ] }
    assert_equal({ "strain" => 24, "coping" => 0 }, scores)
  end

  test "assessment scored only by subscales gets a band per subscale and none in total" do
    assessment = Assessment.create!(slug: "mini", title: "Мини", short_name: "M", description: "d", instructions: "i", primary_scale: "subscales")
    a = assessment.subscales.create!(key: "a", title: "A")
    b = assessment.subscales.create!(key: "b", title: "B")
    [ a, b ].each_with_index do |scale, i|
      q = assessment.questions.create!(position: i + 1, prompt: "q#{i}", subscale: scale)
      q.options.create!(position: 1, label: "нет", value: 0)
      q.options.create!(position: 2, label: "да", value: 3)
      assessment.score_bands.create!(subscale: scale, min_score: 0, max_score: 1, severity: 0, label: "норма #{scale.key}")
      assessment.score_bands.create!(subscale: scale, min_score: 2, max_score: 3, severity: 4, label: "много #{scale.key}")
    end
    attempt = assessment.attempts.create!(visitor_token: "t")
    attempt.answer!(assessment.questions.first, assessment.questions.first.options.last)
    attempt.answer!(assessment.questions.last, assessment.questions.last.options.first)
    attempt.reload

    assert_nil attempt.score_band
    assert_equal [ "много a", "норма b" ], attempt.scale_scores.map { |s| s.score_band.label }
  end

  test "every possible score is covered by exactly one band" do
    Assessment.published.includes(:score_bands, :subscales, questions: :options).each do |assessment|
      if assessment.descriptive?
        assert_empty assessment.score_bands
        next
      end

      scales = assessment.scored_by_subscales? ? assessment.subscales.to_a : [ nil ]
      scales.each do |subscale|
        questions = assessment.questions.select { |q| subscale.nil? || q.assessment_subscale_id == subscale.id }
        max = questions.sum(&:max_value)
        (0..max).each do |score|
          matches = assessment.score_bands.count { |b| b.assessment_subscale_id == subscale&.id && score.between?(b.min_score, b.max_score) }
          assert_equal 1, matches, "#{assessment.short_name} #{subscale&.key}: балл #{score} попадает в #{matches} диапазонов"
        end
      end
    end
  end

  test "step_back! returns to the previous question" do
    assessment = Assessment.find_by!(slug: "oci-r")
    attempt = assessment.attempts.create!(visitor_token: "t")
    q1 = assessment.questions.first
    attempt.answer!(q1, q1.options.first)
    attempt.step_back!

    assert_equal 1, attempt.current_position
    assert attempt.first_question?
  end
end
