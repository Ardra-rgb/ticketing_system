class TicketTrends
  STATUSES = [ "Open", "In Progress", "Resolved", "Closed", "Rejected" ].freeze
  RANGES = {
    "today" => "Today",
    "last_7_days" => "Last 7 days",
    "last_30_days" => "Last 30 days",
    "this_month" => "This month",
    "this_year" => "This year",
    "all_time" => "All time"
  }.freeze

  attr_reader :range_key, :range_label, :range_start, :range_end, :buckets

  def initialize(range_key, now: Time.zone.now)
    @range_key = RANGES.key?(range_key) ? range_key : "last_30_days"
    @range_label = RANGES.fetch(@range_key)
    @range_end = now.in_time_zone
    @granularity = @range_key == "today" ? "hour" :
      %w[this_year all_time].include?(@range_key) ? "month" : "day"
    @range_start = calculate_range_start
    @buckets = build_buckets
  end

  def activity_series
    # Resolution and closure use the timestamps of recorded status changes, not today's ticket status.
    [
      series("Created", "#4f46e5", grouped_counts(Ticket.all, count_column: :id), "created"),
      series("Resolved", "#16a34a", history_counts(status: "Resolved"), "resolved"),
      series("Closed", "#0891b2", history_counts(status: "Closed"), "closed")
    ]
  end

  def assignment_series
    # Each row represents an assignment change, so repeated changes to one ticket are separate events.
    [
      series("Assigned", "#4f46e5", history_counts(event_type: "assignment", distinct: false), "assigned"),
      series("Unassigned", "#ea580c", history_counts(event_type: "unassignment", distinct: false), "unassigned")
    ]
  end

  def status_distribution
    # This is the current system snapshot; it is intentionally independent of the selected date range.
    counts = Ticket.group(:status).count

    STATUSES.map do |status|
      {
        label: status,
        value: counts.fetch(status, 0),
        color: status_color(status)
      }
    end
  end

  def time_range
    range_start...range_end
  end

  private

  def calculate_range_start
    case range_key
    when "today" then range_end.beginning_of_day
    when "last_7_days" then (range_end.to_date - 6).beginning_of_day
    when "last_30_days" then (range_end.to_date - 29).beginning_of_day
    when "this_month" then range_end.beginning_of_month
    when "this_year" then range_end.beginning_of_year
    when "all_time"
      (Ticket.minimum(:created_at) || range_end).in_time_zone.beginning_of_month
    end
  end

  def build_buckets
    first = case @granularity
    when "hour" then range_start.beginning_of_hour
    when "day" then range_start.beginning_of_day
    when "month" then range_start.beginning_of_month
    end

    starts = []
    current = first
    while current <= range_end
      starts << current
      current = case @granularity
      when "hour" then current + 1.hour
      when "day" then current + 1.day
      when "month" then current.advance(months: 1)
      end
    end

    starts.each_with_index.map do |start, index|
      {
        key: bucket_key(start),
        label: bucket_label(start),
        end_at: [ starts[index + 1] || range_end, range_end ].min
      }
    end
  end

  def bucket_key(time)
    case @granularity
    when "hour" then time.in_time_zone.beginning_of_hour
    when "day" then time.in_time_zone.to_date
    when "month" then Date.new(time.year, time.month, 1)
    end
  end

  def bucket_label(time)
    case @granularity
    when "hour" then time.strftime("%-I %p")
    when "day" then time.strftime("%b %-d")
    when "month" then time.strftime("%b %Y")
    end
  end

  def grouped_counts(relation, count_column:, distinct: true)
    # Status activity counts a ticket at most once per bucket; assignment counts retain each event.
    sql = "DATE_TRUNC('#{@granularity}', created_at)"
    relation = relation.where(created_at: time_range).group(Arel.sql(sql))
    counts = distinct ? relation.distinct.count(count_column) : relation.count(count_column)

    counts.each_with_object({}) do |(period, count), result|
      result[bucket_key(period.in_time_zone)] = count
    end
  end

  def history_counts(event_type: "status", status: nil, distinct: true)
    relation = TicketHistory.where(event_type: event_type)
    relation = relation.where(new_value: status) if status
    grouped_counts(relation, count_column: distinct ? :ticket_id : :id, distinct: distinct)
  end

  def series(label, color, grouped_counts, detail)
    {
      label: label,
      color: color,
      detail: detail,
      values: buckets.map { |bucket| grouped_counts.fetch(bucket[:key], 0) }
    }
  end

  def status_color(status)
    {
      "Open" => "#2563eb",
      "In Progress" => "#d97706",
      "Resolved" => "#16a34a",
      "Closed" => "#64748b",
      "Rejected" => "#dc2626"
    }.fetch(status)
  end
end
