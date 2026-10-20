require "test_helper"

class JournalAndAccountTest < ActionDispatch::IntegrationTest
  JSON_HEADERS = { "Accept" => "application/json" }.freeze

  test "journal requires sign in" do
    get journal_entries_path
    assert_redirected_to new_session_path
  end

  test "registration claims anonymous attempts and opens the cabinet" do
    post assessment_attempts_path("gad-7")
    attempt = AssessmentAttempt.last

    post registration_path, params: { user: { display_name: "Тест", email_address: "new@example.com",
                                               password: "password123", password_confirmation: "password123" } }
    assert_redirected_to root_path
    assert_equal User.find_by!(email_address: "new@example.com"), attempt.reload.user

    get cabinet_path
    assert_select "h1", "Привет, Тест"
    assert_select "a[href='#{new_diary_key_path}']"
  end

  test "diary asks to create a key first and explains the price" do
    sign_in_as users(:one)
    get journal_entries_path
    assert_redirected_to new_diary_key_path

    follow_redirect!
    assert_select "h2", /Цена полной приватности/
    assert_match "пропадут навсегда", response.body
    assert_equal "no-store", response.headers["Cache-Control"]
  end

  test "creating a diary key requires the account password" do
    sign_in_as users(:one)

    post diary_key_path, params: { current_password: "wrong", diary_key: fake_diary_key_params }, headers: JSON_HEADERS, as: :json
    assert_response :unprocessable_entity
    assert_nil users(:one).reload.diary_key

    post diary_key_path, params: { current_password: "password", diary_key: fake_diary_key_params }, headers: JSON_HEADERS, as: :json
    assert_response :created
    assert_equal users(:one).reload.diary_key.id, response.parsed_body["vault_id"]

    post diary_key_path, params: { current_password: "password", diary_key: fake_diary_key_params }, headers: JSON_HEADERS, as: :json
    assert_response :conflict
  end

  test "malformed key material is rejected" do
    sign_in_as users(:one)
    post diary_key_path, params: { current_password: "password", diary_key: fake_diary_key_params.merge(password_salt: "x") },
                         headers: JSON_HEADERS, as: :json
    assert_response :unprocessable_entity
  end

  test "server stores only ciphertext and ignores plaintext fields" do
    user = users(:one)
    user.create_diary_key!(fake_diary_key_params)
    sign_in_as user
    payload = fake_ciphertext

    post journal_entries_path, params: { journal_entry: {
      kind: "thought_record", entry_on: Date.current, mood: 3, payload: payload,
      situation: "Коллега не поздоровался", automatic_thought: "Он на меня злится"
    } }
    entry = JournalEntry.last
    assert_redirected_to journal_entry_path(entry)
    assert_equal payload, entry.payload
    assert_equal 3, entry.mood

    follow_redirect!
    assert_select "[data-diary-target=entry][data-payload]"
    assert_no_match "Коллега не поздоровался", response.body
    assert_equal "no-store", response.headers["Cache-Control"]
    assert_select "meta[name=turbo-cache-control][content=no-cache]", 1
  end

  test "plaintext payload is refused" do
    user = users(:one)
    user.create_diary_key!(fake_diary_key_params)
    sign_in_as user

    post journal_entries_path, params: { journal_entry: { kind: "free", entry_on: Date.current, payload: "открытый текст" } }
    assert_response :unprocessable_entity
    assert_equal 0, JournalEntry.count
  end

  test "form fields for diary text have no name and cannot leak" do
    user = users(:one)
    user.create_diary_key!(fake_diary_key_params)
    sign_in_as user
    get new_journal_entry_path(kind: :thought_record)

    assert_select "textarea[data-plain]", minimum: 5
    assert_select "textarea[name]", 0
    assert_select "input[data-plain][name]", 0
    assert_select "input[type=checkbox][data-plain-list][name]", 0
  end

  test "rewrap after recovery requires the password and keeps the recovery wrap" do
    user = users(:one)
    key = user.create_diary_key!(fake_diary_key_params)
    sign_in_as user
    fresh = fake_diary_key_params

    patch diary_key_path, params: { current_password: "wrong", diary_key: fresh }, headers: JSON_HEADERS, as: :json
    assert_response :unprocessable_entity

    patch diary_key_path, params: { current_password: "password", diary_key: fresh }, headers: JSON_HEADERS, as: :json
    assert_response :success
    key.reload
    assert_equal fresh[:password_wrapped_key], key.password_wrapped_key
    assert_not_equal fresh[:recovery_wrapped_key], key.recovery_wrapped_key, "ключ восстановления не меняется"
  end

  test "starting the diary over wipes entries and the key" do
    user = users(:one)
    user.create_diary_key!(fake_diary_key_params)
    user.journal_entries.create!(kind: :free, entry_on: Date.current, payload: fake_ciphertext)
    sign_in_as user

    delete diary_key_path, params: { current_password: "wrong" }
    assert_equal 1, user.journal_entries.count

    delete diary_key_path, params: { current_password: "password" }
    assert_redirected_to new_diary_key_path
    assert_equal 0, user.journal_entries.count
    assert_nil user.reload.diary_key
  end

  test "cannot read another user's entry" do
    other = users(:two)
    other.create_diary_key!(fake_diary_key_params)
    entry = other.journal_entries.create!(kind: :free, entry_on: Date.current, payload: fake_ciphertext)
    users(:one).create_diary_key!(fake_diary_key_params)
    sign_in_as users(:one)

    get journal_entry_path(entry)
    assert_response :not_found
  end

  test "logout clears keys stored in the browser" do
    sign_in_as users(:one)
    delete session_path
    assert_equal '"storage"', response.headers["Clear-Site-Data"]
  end

  test "account deletion requires password and removes everything" do
    user = users(:one)
    sign_in_as user
    user.create_diary_key!(fake_diary_key_params)
    user.journal_entries.create!(kind: :free, entry_on: Date.current, payload: fake_ciphertext)

    delete account_path, params: { password: "wrong" }
    assert User.exists?(user.id)

    delete account_path, params: { password: "password" }
    assert_redirected_to root_path
    assert_not User.exists?(user.id)
    assert_equal 0, JournalEntry.where(user_id: user.id).count
    assert_equal 0, DiaryKey.where(user_id: user.id).count
    assert_equal '"storage"', response.headers["Clear-Site-Data"]
  end

  test "password reset warns that the diary needs the recovery key" do
    user = users(:one)
    user.create_diary_key!(fake_diary_key_params)
    put password_path(user.password_reset_token), params: { password: "new-password", password_confirmation: "new-password" }
    follow_redirect!
    assert_match "ключ восстановления", response.body
  end
end
