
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

  test "admin cannot assign a ticket to a deactivated user" do
    admin = User.create!(
      name: "Assignment Admin",
      email: "assignment-admin@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "admin"
    )
    ticket = admin.tickets.create!(
      title: "Inactive assignee test",
      description: "Should not be assigned",
      priority: "Low",
      status: "Open"
    )
    @alice.update!(is_active: false, deactivated_at: Time.current)

    sign_in_as(admin)
    patch assign_ticket_path(ticket), params: { assignee_id: @alice.id }

    assert_redirected_to ticket_path(ticket)
    assert_nil ticket.reload.assignee_id
  end

  test "assigned view warns when unassigned filter is active" do
    admin = User.create!(
      name: "View Admin",
      email: "view-admin@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "admin"
    )

    sign_in_as(admin)
    get tickets_url, params: { view: "assigned", assignment: "unassigned" }

    assert_response :success
    assert_match "Since the Unassigned Tickets filter is applied, Assigned to Me won&#39;t show tickets", response.body
    assert_match 'data-controller="ticket-filter-warning"', response.body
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

  test "search finds tickets by title" do
    admin = User.create!(
      name: "Admin",
      email: "admin-search@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "admin"
    )

    admin.tickets.create!(
      title: "Database connection timeout",
      description: "The application cannot connect",
      priority: "High",
      status: "Open"
    )

    sign_in_as(admin)
    get tickets_url, params: { search: "database connection" }

    assert_response :success
    assert_match "Database connection timeout", response.body
  end

  test "priority filter only displays matching tickets" do
    admin = User.create!(
      name: "Admin",
      email: "admin-priority@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "admin"
    )

    admin.tickets.create!(
      title: "High priority ticket",
      description: "Urgent",
      priority: "High",
      status: "Open"
    )
    admin.tickets.create!(
      title: "Low priority ticket",
      description: "Not urgent",
      priority: "Low",
      status: "Open"
    )

    sign_in_as(admin)
    get tickets_url, params: { priority: "High" }

    assert_response :success
    assert_match "High priority ticket", response.body
    assert_no_match "Low priority ticket", response.body
  end

  test "numeric search matches only the exact ticket id" do
    admin = User.create!(
      name: "Admin",
      email: "admin-id-search@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "admin"
    )

    ticket_one = admin.tickets.create!(
      title: "First ticket",
      description: "Exact id match",
      priority: "Low",
      status: "Open"
    )
    admin.tickets.create!(
      title: "Other ticket",
      description: "Ticket with another id",
      priority: "Low",
      status: "Open"
    )

    sign_in_as(admin)
    get tickets_url, params: { search: ticket_one.id.to_s }

    assert_response :success
    assert_match "First ticket", response.body
    assert_no_match "Other ticket", response.body
  end

  test "username filter finds tickets created or assigned to that user" do
    admin = User.create!(
      name: "Admin",
      email: "admin-fields@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "admin"
    )

    creator_ticket = @alice.tickets.create!(
      title: "Alice created ticket",
      description: "Account issue",
      priority: "High",
      status: "Open"
    )
    another_user = User.create!(
      name: "Bob",
      email: "bob-username@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "regular"
    )
    assigned_ticket = another_user.tickets.create!(
      title: "Alice assigned ticket",
      description: "Assignment issue",
      priority: "Medium",
      status: "Open",
      assignee: @alice
    )
    another_user.tickets.create!(
      title: "Bob's unrelated ticket",
      description: "Different account",
      priority: "Low",
      status: "Open"
    )
    alice_jones = User.create!(
      name: "Alice Jones",
      email: "alice-jones@test.com",
      password: "password123",
      password_confirmation: "password123",
      role: "regular"
    )
    alice_jones.tickets.create!(
      title: "Similar username ticket",
      description: "Must not match Alice",
      priority: "Low",
      status: "Open"
    )

    sign_in_as(admin)
    get tickets_url, params: {
      username: "Alice"
    }

    assert_response :success
    assert_match creator_ticket.title, response.body
    assert_match assigned_ticket.title, response.body
    assert_no_match "Bob's unrelated ticket", response.body
    assert_no_match "Similar username ticket", response.body
  end

  test "cleared filters can keep the filter panel open" do
    sign_in_as(@alice)

    get tickets_url, params: { filters_open: "1" }

    assert_response :success
    assert_match '<details class="ticket-filters" open>', response.body
    assert_match "Clear Filters", response.body
  end
end
