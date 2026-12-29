class TicketTrendsController < ApplicationController
  # This is an organization-wide summary for signed-in users, not an admin-only page.
  def index
    @trends = TicketTrends.new(params[:range])
    @range_options = TicketTrends::RANGES
    @buckets = @trends.buckets
    @activity_series = @trends.activity_series
    @assignment_series = @trends.assignment_series
    @status_distribution = @trends.status_distribution
    @has_tickets = Ticket.exists?
  end
end
