require "test_helper"

class DiaryKeyTest < ActiveSupport::TestCase
  test "accepts well-formed wrapped key material" do
    key = users(:one).build_diary_key(fake_diary_key_params)
    assert key.valid?, key.errors.full_messages.to_sentence
  end

  test "rejects material of the wrong size or format" do
    { password_salt: Base64.strict_encode64("short"), recovery_wrapped_key: "не base64",
      password_wrapped_key: Base64.strict_encode64(SecureRandom.bytes(32)) }.each do |attribute, value|
      key = users(:one).build_diary_key(fake_diary_key_params.merge(attribute => value))
      assert_not key.valid?
      assert key.errors.key?(attribute), attribute
    end
  end

  test "requires a strong key derivation" do
    key = users(:one).build_diary_key(fake_diary_key_params.merge(kdf_iterations: 1_000))
    assert_not key.valid?
  end

  test "one key per user" do
    users(:one).create_diary_key!(fake_diary_key_params)
    assert_raises(ActiveRecord::RecordNotUnique) { DiaryKey.create!(fake_diary_key_params.merge(user: users(:one))) }
  end
end
