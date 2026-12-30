require "test_helper"

class UserPerformancesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = create_user("Performance Admin", "performance-admin@test.com", "admin")
    @employee = create_user("Performance Employee", "employee@test.com", "regular")
  end

  test "user management links to performance for users and administrators" do
    other_admin = create_user("Another Admin", "another-admin@test.com", "admin")
    sign_in_as(@admin)

    get users_path

    assert_response :success
    assert_select "a.user-performance-link[href='#{performance_user_path(@admin)}']"
    assert_select "a.user-performance-link[href='#{performance_user_path(@employee)}']"
    assert_select "a.user-performance-link[href='#{performance_user_path(other_admin)}']"
  end

  test "admin sees current status distribution and status detail links to tickets" do
    open_ticket = create_ticket(@employee, "Open work", "Open")
    create_ticket(@employee, "In progress work", "In Progress")
    create_ticket(@employee, "Resolved work", "Resolved")
    create_ticket(@employee, "Closed work", "Closed")
    create_ticket(@employee, "Rejected work", "Rejected")
    sign_in_as(@admin)

    get performance_user_path(@employee)

    assert_response :success
    assert_select "svg.performance-status-donut[role='img']"
    assert_select ".performance-status-row", count: 5
    assert_select ".performance-status-count", count: 5
    assert_select ".performance-status-row", text: /Open.*1/

    get performance_user_path(@employee), params: { status: "Open" }

    assert_response :success
    assert_select ".performance-ticket-results a[href='#{ticket_path(open_ticket)}']",
                  text: "Open work"
  end

  test "completion counts and average resolution time use the selected period" do
    ticket = create_ticket(@employee, "Resolved recently", "Resolved")
    TicketHistory.create!(
      ticket: ticket,
      user: @employee,
      event_type: "status",
      old_value: "Open",
      new_value: "In Progress",
      created_at: 3.days.ago
    )
    TicketHistory.create!(
      ticket: ticket,
      user: @employee,
      event_type: "status",
      old_value: "In Progress",
      new_value: "Resolved",
      created_at: 1.day.ago
    )
    closed_ticket = create_ticket(@employee, "Closed recently", "Closed")
    TicketHistory.create!(
      ticket: closed_ticket,
      user: @employee,
      event_type: "status",
      old_value: "Resolved",
      new_value: "Closed",
      created_at: 1.day.ago
    )
    old_ticket = create_ticket(@employee, "Resolved earlier", "Resolved")
    TicketHistory.create!(
      ticket: old_ticket,
      user: @employee,
      event_type: "status",
      old_value: "In Progress",
      new_value: "Resolved",
      created_at: 45.days.ago
    )
    sign_in_as(@admin)

    get performance_user_path(@employee), params: { range: "last_7_days" }

    assert_response :success
    assert_select '[data-metric="resolved"]', text: /1\s+Last 7 days/
    assert_select '[data-metric="closed"]', text: /1\s+Last 7 days/
    assert_select '[data-metric="average-resolution-time"]', text: /2d 0h 0m 0s/
  end

  test "regular users cannot access employee performance pages" do
    regular_user = create_user("Regular Viewer", "regular-viewer@test.com", "regular")
    sign_in_as(regular_user)

    get performance_user_path(@employee)

    assert_redirected_to root_path
  end

  private

  def create_user(name, email, role)
    User.create!(
      name: name,
      email: email,
      password: "password123",
      password_confirmation: "password123",
      role: role
    )
  end

  def create_ticket(creator, title, status)
    creator.tickets.create!(
      title: title,
      description: "Test ticket for #{title}",
      status: status,
      priority: "Medium",
      assignee: @employee
    )
  end
end
