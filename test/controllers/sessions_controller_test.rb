require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  setup do
  @user = User.create!(
    name: "Test User",
    email: "test@example.com",
    password: "password",
    password_confirmation: "password"
  )
end

  test "new" do
    get new_session_path
    assert_response :success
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

  test "create rejects deactivated accounts" do
    @user.update!(is_active: false, deactivated_at: Time.current)

    post session_path,
         params: { email_address: @user.email_address, password: "password" }

    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]
    assert_empty @user.sessions
  end

  test "destroy" do
    sign_in_as(@user)

    delete session_path

    assert_redirected_to new_session_path
    assert_empty cookies[:session_id]
  end
end
