require "test_helper"

class JournalEntryTest < ActiveSupport::TestCase
  test "accepts browser ciphertext" do
    entry = users(:one).journal_entries.new(kind: :thought_record, entry_on: Date.current, mood: 4, payload: fake_ciphertext)
    assert entry.valid?, entry.errors.full_messages.to_sentence
  end

  test "rejects plaintext instead of ciphertext" do
    [ "Мне сегодня грустно", { situation: "Начальник не ответил" }.to_json, { v: 1, iv: "x", ct: "y" }.to_json, "" ].each do |payload|
      entry = users(:one).journal_entries.new(kind: :free, entry_on: Date.current, payload: payload)
      assert_not entry.valid?, "должен отклонить: #{payload.inspect}"
      assert entry.errors.key?(:payload)
    end
  end

  test "ciphertext is additionally encrypted by the server at rest" do
    payload = fake_ciphertext
    entry = users(:one).journal_entries.create!(kind: :free, entry_on: Date.current, payload: payload)
    raw = JournalEntry.connection.select_value("SELECT payload FROM journal_entries WHERE id = #{entry.id}")

    assert_not_includes raw, JSON.parse(payload)["ct"]
    assert_equal payload, entry.reload.payload
  end

  test "there is no plaintext column for diary text" do
    text_columns = JournalEntry.column_names & %w[title body situation automatic_thought emotions evidence_for evidence_against alternative_thought]
    assert_empty text_columns
  end
end
