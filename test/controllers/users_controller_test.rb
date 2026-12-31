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

  test "admin can delete an active user while retaining identity and reopening assigned work" do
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
      status: "In Progress",
      assignee: @user
    )
    open_assigned_ticket = @admin.tickets.create!(
      title: "Keep open ticket open",
      description: "Remove the deleted user's assignment",
      priority: "Low",
      status: "Open",
      assignee: @user
    )
    session = @user.sessions.create!
    old_password_digest = @user.password_digest

    sign_in_as(@admin)

    delete user_path(@user), params: { deletion_reason: "No longer needs account access" }

    assert_redirected_to users_path
    assert_includes flash[:notice], "Developer's account has been deleted."
    assert_includes flash[:notice], "Deletion reason recorded: No longer needs account access."
    assert_includes flash[:notice], "Ticket 'Keep other user's ticket' has been unassigned."
    assert_includes flash[:notice], "Ticket 'Keep open ticket open' has been unassigned."
    assert_not_includes flash[:notice], "Retain ticket after account deletion"
    deleted_user = User.find(@user.id)
    assert_not deleted_user.is_active?
    assert_not_nil deleted_user.deleted_at
    assert_equal "Developer", deleted_user.name
    assert_equal "No longer needs account access", deleted_user.deletion_reason
    assert_not_equal old_password_digest, deleted_user.password_digest
    assert_not_equal "developer-users@test.com", deleted_user.email
    assert Ticket.exists?(created_ticket.id)
    assert_equal deleted_user.id, created_ticket.reload.user_id
    assert Comment.exists?(comment.id)
    assert_equal deleted_user.id, comment.reload.user_id
    assert TicketHistory.exists?(history.id)
    assert_equal deleted_user.id, history.reload.user_id
    assert_nil other_ticket.reload.assignee_id
    assert_equal "Open", other_ticket.status
    assert_nil open_assigned_ticket.reload.assignee_id
    assert_equal "Open", open_assigned_ticket.status
    assert_not Session.exists?(session.id)
    assert_equal @admin.id, other_ticket.ticket_histories.order(:id).last(2).first.user_id
    assert_equal "status", other_ticket.ticket_histories.order(:id).last.event_type
    assert_equal "In Progress", other_ticket.ticket_histories.order(:id).last.old_value
    assert_equal "Open", other_ticket.ticket_histories.order(:id).last.new_value

    get ticket_path(created_ticket)

    assert_response :success
    assert_includes response.body, "Developer"
    assert_not_includes response.body, "Deleted user"

    get tickets_path, params: { username: "Developer" }

    assert_response :success
    assert_select "a", text: "Retain ticket after account deletion"

    get users_path

    assert_response :success
    assert_select ".user-info h3", text: "Developer", count: 0
  end

  test "deleted user cannot log in again" do
    sign_in_as(@admin)

    delete user_path(@user)
    assert_includes flash[:notice], "Developer's account has been deleted."
    assert_not_includes flash[:notice], "has been unassigned."
    assert_nil @user.reload.deletion_reason

    delete session_path

    post session_path, params: {
      email_address: "developer-users@test.com",
      password: "password123"
    }

    assert_redirected_to new_session_path
    assert_empty User.find(@user.id).sessions
  end

  test "active accounts show deactivate and delete actions together" do
    sign_in_as(@admin)

    get users_path

    assert_response :success
    assert_select "form[action='#{deactivate_user_path(@user)}'] button", text: "Deactivate"
    assert_select "form[action='#{user_path(@user)}'] textarea[name='deletion_reason'][id='deletion_reason_user_#{@user.id}']"
    assert_select "form[action='#{user_path(@user)}'] label[for='deletion_reason_user_#{@user.id}']",
                  text: "Reason for deletion"
    assert_select ".user-delete-optional", text: "Optional"
    assert_select "form[action='#{user_path(@user)}'] input[type='submit'][value='Delete']"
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
