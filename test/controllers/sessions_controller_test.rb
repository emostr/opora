require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  setup { @user = User.take }

  test "new" do
    get new_session_path
    assert_response :success
    assert_select "main", text: /Если вы потеряете пароль, восстановить доступ к аккаунту не получится/
    assert_select "main", text: /Храните пароль и ключ восстановления дневника в надёжном месте/
    assert_select "a[href='/passwords/new']", count: 0
  end

  test "password reset routes and tokens are disabled" do
    get "/passwords/new"
    assert_response :not_found

    post "/passwords", params: { email_address: @user.email_address }
    assert_response :not_found

    put "/passwords/old-token", params: { password: "new-password" }
    assert_response :not_found

    assert_not_respond_to @user, :password_reset_token
    assert @user.reload.authenticate("password")
  end

  test "create with valid credentials" do
    post session_path, params: { email_address: @user.email_address, password: "password" }

    assert_redirected_to root_path
    assert cookies[:session_id]
  end

  test "create with invalid credentials" do
    post session_path, params: { email_address: @user.email_address, password: "wrong" }

    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]
  end

  test "destroy" do
    sign_in_as(User.take)

    delete session_path

    assert_redirected_to root_path
    assert_empty cookies[:session_id]
  end
end
