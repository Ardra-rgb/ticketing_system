# Builds shared, filter-aware data for the employee analytics page and its downloads.
class EmployeePerformanceReport
  RANGES = {
    "today" => "Today",
    "last_7_days" => "Last 7 days",
    "last_month" => "Last month",
    "this_year" => "This year"
  }.freeze
  PRIORITIES = {
    "all" => "All",
    "High" => "High",
    "Medium" => "Medium",
    "Low" => "Low"
  }.freeze
  STATUSES = [ "Open", "In Progress", "Resolved", "Closed", "Rejected" ].freeze
  REPORTS = {
    "priority" => "Employee Priority Report",
    "assignment_status" => "Employee Assignment Status Report",
    "resolution_time" => "Employee Resolution Time Report"
  }.freeze

  attr_reader :range_key, :priority, :range_start, :range_end, :selected_employee_ids

  # Apply the same date, priority, and employee filters to every comparison and report.
  def initialize(range:, priority:, employee_ids:, now: Time.zone.now)
    @users = User.where(deleted_at: nil).order(:name)
    @range_key = RANGES.key?(range) ? range : "last_7_days"
    @priority = PRIORITIES.key?(priority) ? priority : "all"
    requested_ids = Array(employee_ids).reject(&:blank?)
    @employee_filter_active = requested_ids.any?
    valid_ids = requested_ids.filter_map do |value|
      Integer(value.to_s, 10)
    rescue ArgumentError, TypeError
      nil
    end
    @selected_employee_ids = @employee_filter_active ? @users.where(id: valid_ids).pluck(:id) : nil
    @range_start, @range_end = calculate_range(now.in_time_zone)
  end

  def range_label
    RANGES.fetch(range_key)
  end

  def priority_label
    PRIORITIES.fetch(priority)
  end

  def time_range
    range_start...range_end
  end

  def employee_filter_active?
    @employee_filter_active
  end

  def available_employees
    @users.to_a
  end

  def employees
    return available_employees unless employee_filter_active?

    @users.where(id: selected_employee_ids).to_a
  end

  def selected_for_filter?(employee_id)
    employee_filter_active? && selected_employee_ids.include?(employee_id)
  end

  def employee_filter_label
    return "All employees" unless employee_filter_active?
    available_ids = available_employees.map(&:id)
    return "All employees" if selected_employee_ids.sort == available_ids.sort

    names = employees.map(&:name)
    return "No employees selected" if names.empty?
    return names.first if names.one?
    return names.join(", ") if names.length == 2

    "#{names.length} employees selected"
  end

  def filter_params
    filters = { range: range_key, priority: priority }
    filters[:employee_ids] = selected_employee_ids if employee_filter_active?
    filters
  end

  def filter_summary
    "#{range_label} | Priority: #{priority_label} | Employees: #{employee_filter_label}"
  end

  # Ticket volume and unassigned counts use ticket creation dates and current assignment.
  def total_ticket_count
    period_tickets.count
  end

  def unassigned_ticket_count
    period_tickets.where(assignee_id: nil).count
  end

  # Resolved counts use the selected period's resolution events and selected employees.
  def resolved_ticket_count
    selected_resolution_entries.map { |entry| entry[:ticket_id] }.uniq.length
  end

  def resolved_comparison_rows
    summaries.map do |summary|
      {
        label: summary[:employee].name,
        value: summary[:resolved_count],
        display: summary[:resolved_count].to_s
      }
    end
  end

  def resolution_time_comparison_rows
    summaries.map do |summary|
      seconds = summary[:average_seconds]
      {
        label: summary[:employee].name,
        value: seconds ? seconds / 3600.0 : 0,
        display: seconds ? "#{(seconds / 3600.0).round(1)}h" : "No data"
      }
    end
  end

  # The headline average deliberately includes every non-deleted employee, including admins.
  def average_resolution_seconds_for_all_employees
    average_seconds(resolution_entries.filter_map { |entry| entry[:seconds] })
  end

  def priority_report_rows
    selected_employees = employees
    return [] if selected_employees.empty?

    employee_ids = selected_employees.map(&:id)
    tickets = period_tickets.where(assignee_id: employee_ids)
    counts = tickets.group(:assignee_id, :priority).count
    totals = tickets.group(:assignee_id).count

    selected_employees.map do |employee|
      [
        employee.name,
        counts.fetch([ employee.id, "High" ], 0),
        counts.fetch([ employee.id, "Medium" ], 0),
        counts.fetch([ employee.id, "Low" ], 0),
        totals.fetch(employee.id, 0)
      ]
    end
  end

  def assignment_status_report_rows
    selected_employees = employees
    return [] if selected_employees.empty?

    employee_ids = selected_employees.map(&:id)
    tickets = period_tickets.where(assignee_id: employee_ids)
    counts = tickets.group(:assignee_id, :status).count
    totals = tickets.group(:assignee_id).count

    selected_employees.map do |employee|
      [
        employee.name,
        totals.fetch(employee.id, 0),
        *STATUSES.map { |status| counts.fetch([ employee.id, status ], 0) }
      ]
    end
  end

  def resolution_time_report_rows
    entries = selected_resolution_entries
    counts = entries.group_by { |entry| entry[:user_id] }
    averages = counts.transform_values do |employee_entries|
      average_seconds(employee_entries.filter_map { |entry| entry[:seconds] })
    end

    entries.map do |entry|
      [
        entry[:employee_name],
        counts.fetch(entry[:user_id]).map { |item| item[:ticket_id] }.uniq.length,
        "##{entry[:ticket_id]} - #{entry[:ticket_title]}",
        format_duration(entry[:seconds]),
        format_duration(averages[entry[:user_id]])
      ]
    end
  end

  def report_table(report_key)
    case report_key
    when "priority"
      {
        title: REPORTS.fetch(report_key),
        headers: [ "Employee Name", "High", "Medium", "Low", "Total" ],
        rows: priority_report_rows
      }
    when "assignment_status"
      {
        title: REPORTS.fetch(report_key),
        headers: [ "Employee Name", "Assigned Tickets", *STATUSES ],
        rows: assignment_status_report_rows
      }
    when "resolution_time"
      {
        title: REPORTS.fetch(report_key),
        headers: [
          "Employee Name",
          "Resolved Tickets",
          "Resolved Ticket",
          "Individual Resolution Time",
          "Average Resolution Time"
        ],
        rows: resolution_time_report_rows
      }
    end
  end

  def format_duration(seconds)
    return "Not available" unless seconds

    days, remainder = seconds.round.divmod(86_400)
    hours, remainder = remainder.divmod(3_600)
    minutes, seconds = remainder.divmod(60)
    [ "#{days}d", "#{hours}h", "#{minutes}m", "#{seconds}s" ].join(" ")
  end

  private

  # "Last month" is the previous calendar month; all other ranges end at the current time.
  def calculate_range(now)
    case range_key
    when "today"
      [ now.beginning_of_day, now ]
    when "last_7_days"
      [ (now.to_date - 6).beginning_of_day, now ]
    when "last_month"
      current_month = now.beginning_of_month
      [ current_month - 1.month, current_month ]
    when "this_year"
      [ now.beginning_of_year, now ]
    end
  end

  def period_tickets
    scope = Ticket.where(created_at: time_range)
    scope = scope.where(priority: priority) unless priority == "all"
    scope
  end

  # Resolution durations pair each resolved event with its latest unconsumed In Progress event.
  def resolution_entries
    @resolution_entries ||= build_resolution_entries
  end

  def selected_resolution_entries
    return resolution_entries unless employee_filter_active?

    resolution_entries.select do |entry|
      selected_employee_ids.include?(entry[:user_id])
    end
  end

  def build_resolution_entries
    events = TicketHistory.joins(:ticket, :user)
                          .where(event_type: "status", new_value: "Resolved", created_at: time_range)
                          .where(users: { deleted_at: nil })
    events = events.where(tickets: { priority: priority }) unless priority == "all"
    resolved_events = events.order(:created_at, :id)
                            .pluck(
                              "ticket_histories.id",
                              "ticket_histories.ticket_id",
                              "ticket_histories.user_id",
                              "ticket_histories.created_at",
                              "tickets.title"
                            )
    return [] if resolved_events.empty?

    selected_events = resolved_events.index_by(&:first)
    ticket_ids = resolved_events.map { |event| event[1] }.uniq
    status_history = TicketHistory.where(
      ticket_id: ticket_ids,
      event_type: "status",
      new_value: [ "In Progress", "Resolved" ]
    ).order(:created_at, :id).pluck(:id, :ticket_id, :new_value, :created_at)
    users_by_id = @users.where(id: resolved_events.map { |event| event[2] }.uniq).index_by(&:id)
    active_start = {}
    entries = []

    status_history.each do |event_id, ticket_id, status, occurred_at|
      if status == "In Progress"
        active_start[ticket_id] = occurred_at
      else
        started_at = active_start.delete(ticket_id)
        resolved_event = selected_events[event_id]
        next unless resolved_event

        employee = users_by_id[resolved_event[2]]
        entries << {
          ticket_id: ticket_id,
          ticket_title: resolved_event[4],
          user_id: resolved_event[2],
          employee_name: employee.name,
          resolved_at: resolved_event[3],
          seconds: started_at ? resolved_event[3] - started_at : nil
        }
      end
    end

    entries.sort_by { |entry| [ entry[:employee_name].downcase, entry[:resolved_at], entry[:ticket_id] ] }
  end

  def summaries
    @summaries ||= employees.map do |employee|
      entries = selected_resolution_entries.select { |entry| entry[:user_id] == employee.id }
      durations = entries.filter_map { |entry| entry[:seconds] }
      {
        employee: employee,
        resolved_count: entries.map { |entry| entry[:ticket_id] }.uniq.length,
        average_seconds: average_seconds(durations)
      }
    end
  end

  def average_seconds(values)
    values.empty? ? nil : values.sum.to_f / values.length
  end
end
