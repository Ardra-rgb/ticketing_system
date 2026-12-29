require "test_helper"

class TicketTrendsControllerTest < ActionDispatch::IntegrationTest
  test "regular users can view overall trends and see the navbar link" do
    user = create_user("Trends User", "trends-user@test.com", "regular")
    user.tickets.create!(
      title: "Trend ticket",
      description: "Ticket for trends",
      status: "Open",
      priority: "High"
    )

    sign_in_as(user)
    get ticket_trends_path

    assert_response :success
    assert_select "a[href='#{ticket_trends_path}']", text: "Ticket Trends"
    assert_select ".trends-status-card strong", text: "1"
  end

  test "admins can view the same overall trends page" do
    admin = create_user("Trends Admin", "trends-admin@test.com", "admin")

    sign_in_as(admin)
    get ticket_trends_path

    assert_response :success
    assert_select "h1", "Ticket Trends"
  end

  test "date range filters activity while status totals remain current" do
    user = create_user("Range User", "range-user@test.com", "regular")
    user.tickets.create!(
      title: "Old ticket",
      description: "Outside the selected period",
      status: "Open",
      priority: "Low",
      created_at: 40.days.ago
    )

    sign_in_as(user)
    get ticket_trends_path, params: { range: "last_7_days" }

    assert_response :success
    assert_select ".trends-panel", text: /Current counts are a snapshot/
    # Both activity and assignment tables should contain one row for each of the seven days.
    assert_select ".trends-table tbody tr", count: 14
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
end
