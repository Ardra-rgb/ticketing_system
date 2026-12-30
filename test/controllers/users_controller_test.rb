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

  test "admin can delete an active user while retaining their business records" do
    created_ticket = @user.tickets.create!(
      title: "Retain ticket after account deletion",
      description: "Keep ticket and history after deleting its creator",
      priority: "Low",
      status: "Open"
    )
    comment = created_ticket.comments.create!(user: @user, content: "Retained comment")
    history = created_ticket.ticket_histories.create!(
      user: @user,
      event_type: "status",
      old_value: "Open",
      new_value: "In Progress"
    )
    other_ticket = @admin.tickets.create!(
      title: "Keep other user's ticket",
      description: "Only its assignment is removed",
      priority: "High",
      status: "Open",
      assignee: @user
    )
    session = @user.sessions.create!

    sign_in_as(@admin)

    delete user_path(@user)

    assert_redirected_to users_path
    assert_not User.exists?(@user.id)
    assert Ticket.exists?(created_ticket.id)
    assert_nil created_ticket.reload.user_id
    assert Comment.exists?(comment.id)
    assert_nil comment.reload.user_id
    assert TicketHistory.exists?(history.id)
    assert_nil history.reload.user_id
    assert_nil other_ticket.reload.assignee_id
    assert_not Session.exists?(session.id)
    assert_equal @admin.id, other_ticket.ticket_histories.last.user_id

    get ticket_path(created_ticket)

    assert_response :success
    assert_operator response.body.scan("Deleted user").size, :>=, 3
  end

  test "active accounts show deactivate and delete actions together" do
    sign_in_as(@admin)

    get users_path

    assert_response :success
    assert_select "form[action='#{deactivate_user_path(@user)}'] button", text: "Deactivate"
    assert_select "form[action='#{user_path(@user)}'] button", text: "Delete"
  end

  test "admin cannot delete their own account" do
    sign_in_as(@admin)

    delete user_path(@admin)

    assert_redirected_to users_path
    assert User.exists?(@admin.id)
  end

  test "non-admin cannot deactivate an account" do
    sign_in_as(@user)

    patch deactivate_user_path(@admin)

    assert_redirected_to root_path
    assert @admin.reload.is_active?
  end
end
