require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "downcases and strips email_address" do
    user = User.new(email_address: " DOWNCASED@EXAMPLE.COM ")
    assert_equal("downcased@example.com", user.email_address)
  end

  test "email is encrypted at rest but still searchable" do
    user = User.create!(email_address: "secret@example.com", password: "password123")
    raw = User.connection.select_value("SELECT email_address FROM users WHERE id = #{user.id}")

    assert_not_includes raw, "secret@example.com"
    assert_equal user, User.find_by(email_address: "SECRET@example.com")
  end

  test "claims anonymous records by visitor token" do
    user = users(:one)
    attempt = Assessment.find_by!(slug: "gad-7").attempts.create!(visitor_token: "tok")
    playthrough = Playthrough.start!(Story.find_by!(slug: "metro"), user: nil, visitor_token: "tok")
    other = Assessment.find_by!(slug: "gad-7").attempts.create!(visitor_token: "someone-else")

    user.claim_visitor_records!("tok")

    assert_equal user, attempt.reload.user
    assert_nil attempt.visitor_token
    assert_equal user, playthrough.reload.user
    assert_nil other.reload.user
  end

  test "destroying a user removes all personal data" do
    user = users(:one)
    user.journal_entries.create!(kind: :free, entry_on: Date.current, payload: fake_ciphertext)
    user.create_diary_key!(fake_diary_key_params)
    answer_all!(Assessment.find_by!(slug: "gad-7").attempts.create!(user: user))

    assert_difference -> { JournalEntry.count } => -1, -> { AssessmentAttempt.count } => -1, -> { AttemptAnswer.count } => -7, -> { DiaryKey.count } => -1 do
      user.destroy!
    end
  end
end
