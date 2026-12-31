require "test_helper"

class EmployeePerformanceReportTest < ActiveSupport::TestCase
  setup do
    @admin = create_user("Report Admin", "report-admin@test.com", "admin")
    @employee = create_user("Report Employee", "report-employee@test.com", "regular")
  end

  # Lock down the inclusive calendar periods used by the shared analytics filters.
  test "date ranges use today, rolling seven days, previous calendar month, and this year" do
    now = Time.zone.local(2025, 5, 20, 12)

    expected_starts = {
      "today" => Time.zone.local(2025, 5, 20),
      "last_7_days" => Time.zone.local(2025, 5, 14),
      "last_month" => Time.zone.local(2025, 4, 1),
      "this_year" => Time.zone.local(2025, 1, 1)
    }

    expected_starts.each do |range_key, expected_start|
      report = build_report(range: range_key, now: now)
      assert_equal expected_start, report.range_start
      assert_equal now, report.range_end unless range_key == "last_month"
    end

    last_month = build_report(range: "last_month", now: now)
    assert_equal Time.zone.local(2025, 5, 1), last_month.range_end
  end

  # Verify ticket cohort, priority, and employee filters agree in report totals and rows.
  test "priority report applies date, priority, and selected employee filters" do
    now = Time.zone.local(2025, 5, 20, 12)
    create_ticket(@employee, "In-range high", "High", now - 4.days)
    create_ticket(@employee, "In-range low", "Low", now - 4.days)
    create_ticket(@employee, "Prior month high", "High", now - 2.months)
    create_ticket(@admin, "Other employee high", "High", now - 4.days)

    report = build_report(
      range: "last_7_days",
      priority: "High",
      employee_ids: [ @employee.id ],
      now: now
    )

    assert_equal 2, report.total_ticket_count
    assert_equal [ [ "Report Employee", 1, 0, 0, 1 ] ], report.priority_report_rows
  end

  private

  # Keep report tests isolated from account setup and ticket creation details.
  def create_user(name, email, role)
    User.create!(
      name: name,
      email: email,
      password: "password123",
      password_confirmation: "password123",
      role: role
    )
  end

  def create_ticket(creator, title, priority, created_at)
    creator.tickets.create!(
      title: title,
      description: "Report test ticket",
      status: "Open",
      priority: priority,
      assignee: creator,
      created_at: created_at
    )
  end

  def build_report(range:, priority: "all", employee_ids: nil, now:)
    EmployeePerformanceReport.new(
      range: range,
      priority: priority,
      employee_ids: employee_ids,
      now: now
    )
  end
end
