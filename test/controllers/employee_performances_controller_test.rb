require "test_helper"

class EmployeePerformancesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = create_user("Analytics Admin", "analytics-admin@test.com", "admin")
    @employee = create_user("Analyst One", "analyst-one@test.com", "regular")
  end

  # Verify the admin entry point exposes the filters, charts, reports, and download actions.
  test "admin can view employee analytics with all reports and employee options" do
    sign_in_as(@admin)

    get employee_performance_path

    assert_response :success
    assert_select "a[href='#{employee_performance_path}']", text: "Employee Performance"
    assert_select "h1", "Employee Performance"
    assert_select ".employee-performance-metric", count: 3
    assert_select "svg.employee-comparison-chart", count: 2
    assert_select "table[data-report]", count: 3
    assert_select ".employee-filter-option", count: 2
    assert_select ".employee-filter-option input[type='checkbox'][checked]", count: 0
    assert_select ".employee-report-download[href*='.xlsx']", count: 3
    assert_select ".employee-report-download[href*='.pdf']", count: 3
  end

  # Multi-select filtering keeps chosen rows while the headline average still includes all staff.
  test "selected filters update employee comparisons while average includes admins" do
    now = Time.current
    other_employee = create_user("Analyst Two", "analyst-two@test.com", "regular")
    employee_ticket = create_resolved_ticket(
      @employee,
      @employee,
      "Employee high ticket",
      "High",
      now - 4.hours,
      now - 2.hours
    )
    create_resolved_ticket(
      @admin,
      @admin,
      "Admin high ticket",
      "High",
      now - 5.hours,
      now - 2.hours
    )
    other_employee_ticket = create_resolved_ticket(
      other_employee,
      other_employee,
      "Other employee high ticket",
      "High",
      now - 7.hours,
      now - 2.hours
    )
    create_resolved_ticket(
      @employee,
      @employee,
      "Employee medium ticket",
      "Medium",
      now - 3.hours,
      now - 1.hour
    )
    @employee.tickets.create!(
      title: "Unassigned high ticket",
      description: "Current assignment is empty",
      status: "Open",
      priority: "High",
      created_at: now
    )

    sign_in_as(@admin)
    get employee_performance_path, params: {
      range: "last_7_days",
      priority: "High",
      employee_ids: [ @employee.id, @admin.id ]
    }

    assert_response :success
    assert_select ".metric-total strong", text: "4"
    assert_select ".metric-unassigned strong", text: "1"
    assert_select ".metric-resolved strong", text: "2"
    assert_select ".employee-overall-average strong", text: "0d 3h 20m 0s"
    assert_select "table[data-report='priority'] tbody th[scope='row']", text: "Analyst One"
    assert_select "table[data-report='priority'] tbody th[scope='row']", text: "Analytics Admin"
    assert_select "table[data-report='priority'] tbody th[scope='row']", count: 2
    assert_select "table[data-report='resolution_time'] tbody td",
                  text: "##{employee_ticket.id} - Employee high ticket"
    assert_select "table[data-report='resolution_time'] tbody td",
                  text: "##{other_employee_ticket.id} - Other employee high ticket",
                  count: 0
  end

  # Every report type must produce actual downloadable spreadsheet and PDF bytes.
  test "each filtered report downloads as a valid Excel workbook and PDF" do
    create_resolved_ticket(
      @employee,
      @employee,
      "Exported ticket",
      "High",
      3.hours.ago,
      1.hour.ago
    )
    sign_in_as(@admin)

    EmployeePerformanceReport::REPORTS.each_key do |report_key|
      get employee_performance_export_path(
        report: report_key,
        format: "xlsx",
        range: "today",
        priority: "High",
        employee_ids: [ @employee.id ]
      )

      assert_response :success
      assert_equal EmployeePerformanceExport::XLSX_MIME_TYPE, response.media_type
      assert response.body.start_with?("PK")

      get employee_performance_export_path(
        report: report_key,
        format: "pdf",
        range: "today",
        priority: "High",
        employee_ids: [ @employee.id ]
      )

      assert_response :success
      assert_equal "application/pdf", response.media_type
      assert response.body.start_with?("%PDF-")
    end
  end

  # Organization-wide performance data is restricted to administrators.
  test "regular users cannot access employee analytics" do
    sign_in_as(@employee)

    get employee_performance_path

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

  # Resolution events drive completion reports; setup histories to verify measured durations.
  def create_resolved_ticket(creator, resolver, title, priority, started_at, resolved_at)
    ticket = creator.tickets.create!(
      title: title,
      description: "Ticket for performance report",
      priority: priority,
      status: "Resolved",
      assignee: resolver,
      created_at: resolved_at - 2.days
    )
    TicketHistory.create!(
      ticket: ticket,
      user: resolver,
      event_type: "status",
      old_value: "Open",
      new_value: "In Progress",
      created_at: started_at
    )
    TicketHistory.create!(
      ticket: ticket,
      user: resolver,
      event_type: "status",
      old_value: "In Progress",
      new_value: "Resolved",
      created_at: resolved_at
    )
    ticket
  end
end
