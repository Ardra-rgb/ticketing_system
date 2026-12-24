require "test_helper"

class UsersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = User.create!(
      name: "Admin",
      email: "admin-users@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "admin"
    )
    @user = User.create!(
      name: "Developer",
      email: "developer-users@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "regular"
    )
  end

  test "admin deactivation unassigns tickets and retains tickets created by the user" do
    created_ticket = @user.tickets.create!(
      title: "Created by developer",
      description: "Keep this ticket",
      priority: "Low",
      status: "Open"
    )
    assigned_ticket = @admin.tickets.create!(
      title: "Assigned to developer",
      description: "Remove the assignment",
      priority: "Medium",
      status: "Open",
      assignee: @user
    )
    session = @user.sessions.create!

    sign_in_as(@admin)
    patch deactivate_user_path(@user)

    assert_redirected_to users_path
    assert_not @user.reload.is_active?
    assert_not_nil @user.deactivated_at
    assert_not Session.exists?(session.id)
    assert Ticket.exists?(created_ticket.id)
    assert_nil assigned_ticket.reload.assignee_id
    assert_equal "unassignment", assigned_ticket.ticket_histories.last.event_type
    assert_equal @admin.id, assigned_ticket.ticket_histories.last.user_id
  end

  test "admin can reactivate a deactivated account" do
    @user.update!(is_active: false, deactivated_at: Time.current)

    sign_in_as(@admin)
    patch reactivate_user_path(@user)

    assert_redirected_to users_path
    assert @user.reload.is_active?
    assert_nil @user.deactivated_at
  end

  test "admin can delete only a deactivated account and its records" do
    created_ticket = @user.tickets.create!(
      title: "Delete with user",
      description: "This ticket belongs to the deleted user",
      priority: "Low",
      status: "Open"
    )
    other_ticket = @admin.tickets.create!(
      title: "Keep other user's ticket",
      description: "Only its assignment is removed",
      priority: "High",
      status: "Open",
      assignee: @user
    )
    other_ticket.comments.create!(user: @user, content: "User comment")

    sign_in_as(@admin)

    delete user_path(@user)
    assert_redirected_to users_path
    assert User.exists?(@user.id)

    patch deactivate_user_path(@user)
    delete user_path(@user)

    assert_redirected_to users_path
    assert_not User.exists?(@user.id)
    assert_not Ticket.exists?(created_ticket.id)
    assert_nil other_ticket.reload.assignee_id
    assert_not Comment.exists?(user_id: @user.id)
  end

  test "non-admin cannot deactivate an account" do
    sign_in_as(@user)

    patch deactivate_user_path(@admin)

    assert_redirected_to root_path
    assert @admin.reload.is_active?
  end
end
