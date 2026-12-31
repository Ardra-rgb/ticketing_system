class UserPerformancesController < ApplicationController
  before_action :require_admin

  def show
    @user = User.where(deleted_at: nil).find(params[:id])
    @performance = UserPerformance.new(@user, params[:range])
    @range_options = TicketTrends::RANGES
    @status_distribution = @performance.status_distribution
    @detail_status = params[:status].presence

    return unless @detail_status

    unless UserPerformance::STATUSES.include?(@detail_status)
      redirect_to performance_user_path(@user, range: @performance.trends.range_key),
                  alert: "Invalid ticket status."
      return
    end

    @detail_tickets = @performance.tickets_for_status(@detail_status)
  end

  private

  def require_admin
    return if Current.user&.admin?

    redirect_to root_path, alert: "Not authorized."
  end
end
