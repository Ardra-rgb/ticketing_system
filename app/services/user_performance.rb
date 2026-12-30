require "set"

class UserPerformance
  STATUSES = TicketTrends::STATUSES
  STATUS_COLORS = {
    "Open" => "#2563eb",
    "In Progress" => "#d97706",
    "Resolved" => "#16a34a",
    "Closed" => "#64748b",
    "Rejected" => "#dc2626"
  }.freeze

  attr_reader :user, :trends

  def initialize(user, range_key)
    @user = user
    @trends = TicketTrends.new(range_key)
  end

  def currently_assigned_count
    user.assigned_tickets.count
  end

  def resolved_count
    status_events("Resolved").distinct.count(:ticket_id)
  end

  def closed_count
    status_events("Closed").distinct.count(:ticket_id)
  end

  def average_resolution_seconds
    durations = resolution_durations
    durations.empty? ? nil : durations.sum.to_f / durations.size
  end

  def status_distribution
    # Current assignment and status are snapshots; historical completion metrics use events below.
    counts = Ticket.where(assignee_id: user.id).group(:status).count

    STATUSES.map do |status|
      {
        label: status,
        value: counts.fetch(status, 0),
        color: STATUS_COLORS.fetch(status)
      }
    end
  end

  def tickets_for_status(status)
    Ticket.where(assignee_id: user.id, status: status)
          .order(created_at: :desc, id: :desc)
  end

  private

  def status_events(status)
    # Completion credit belongs to the account that recorded the transition.
    TicketHistory.where(
      user_id: user.id,
      event_type: "status",
      new_value: status,
      created_at: trends.time_range
    )
  end

  def resolution_durations
    resolved_events = status_events("Resolved").order(:created_at, :id)
                                                .pluck(:ticket_id, :created_at)
    return [] if resolved_events.empty?

    ticket_ids = resolved_events.map(&:first).uniq
    history = TicketHistory.where(
      ticket_id: ticket_ids,
      event_type: "status",
      new_value: [ "In Progress", "Resolved" ]
    ).order(:created_at, :id).pluck(:ticket_id, :user_id, :new_value, :created_at)

    # Pair each in-range resolution by this user with its latest preceding In Progress event.
    resolved_in_range = resolved_events.to_set
    started_at = {}
    durations = []

    history.each do |ticket_id, actor_id, status, occurred_at|
      if status == "In Progress"
        started_at[ticket_id] = occurred_at
      elsif actor_id == user.id && resolved_in_range.include?([ ticket_id, occurred_at ])
        start = started_at.delete(ticket_id)
        durations << occurred_at - start if start
      end
    end

    durations
  end
end
