
require "test_helper"

class TicketsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = User.create!(
      name: "Alice",
      email: "alice@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "regular"
    )
  end

  test "regular user can create a ticket" do
    sign_in_as(@alice)

    assert_difference("Ticket.count", 1) do
      post tickets_url, params: {
        ticket: {
          title: "Internet issue",
          description: "Internet is not working",
          priority: "High"
        }
      }
    end

    assert_redirected_to tickets_path

    ticket = Ticket.last
    assert_equal "Alice", ticket.user.name
    assert_equal "Open", ticket.status
  end

  test "regular user cannot view another user's ticket" do
    anu = User.create!(
      name: "Anu",
      email: "anu@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "regular"
    )

    anu_ticket = anu.tickets.create!(
      title: "Private ticket",
      description: "Anu's private issue",
      priority: "High",
      status: "Open"
    )

    sign_in_as(@alice)

    get ticket_url(anu_ticket)

    assert_response :not_found
  end


  test "regular user can view a ticket assigned to them" do
    anu = User.create!(
      name: "Anu",
      email: "anu2@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "regular"
    )

    ticket = anu.tickets.create!(
      title: "Payment issue",
      description: "Payment is not working",
      priority: "Medium",
      status: "Open",
      assignee: @alice
    )

    sign_in_as(@alice)

    get ticket_url(ticket)

    assert_response :success
  end
  test "admin can view tickets created by different users" do
    admin = User.create!(
      name: "Admin",
      email: "admin@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "admin"
    )

    anu = User.create!(
      name: "Anu",
      email: "anu3@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "regular"
    )

    anu.tickets.create!(
      title: "Anu private ticket",
      description: "This ticket belongs to Anu",
      priority: "High",
      status: "Open"
    )

    sign_in_as(admin)

    get tickets_url

    assert_response :success
    assert_match "Anu private ticket", response.body
  end
end
