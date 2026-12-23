class TicketsController < ApplicationController
  


def index
  @status_options = ["Open", "In Progress", "Resolved", "Closed", "Rejected"]
  @priority_options = ["Low", "Medium", "High"]

  # Start with tickets the current user is authorized to view
  tickets = visible_tickets

  # Join users twice: once for creator and once for assignee
  tickets = tickets.joins(
    "LEFT JOIN users AS creators ON creators.id = tickets.user_id"
  ).joins(
    "LEFT JOIN users AS assignees ON assignees.id = tickets.assignee_id"
  )

  # Search by ticket ID, creator/assignee name,
  # creator/assignee email, and priority
  if params[:search].present?
    search_term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:search].strip)}%"

    tickets = tickets.where(
      "CAST(tickets.id AS TEXT) ILIKE :search
       OR creators.name ILIKE :search
       OR creators.email ILIKE :search
       OR assignees.name ILIKE :search
       OR assignees.email ILIKE :search
       OR tickets.priority ILIKE :search",
      search: search_term
    )
  end

  # Filter by status
  if params[:status].present? && @status_options.include?(params[:status])
    tickets = tickets.where(status: params[:status])
  end

  # Filter by priority
  if params[:priority].present? && @priority_options.include?(params[:priority])
    tickets = tickets.where(priority: params[:priority])
  end

  # Filter by assignment status
  case params[:assignment]
  when "assigned"
    tickets = tickets.where.not(assignee_id: nil)

  when "unassigned"
    tickets = tickets.where(assignee_id: nil)
  end

  # Consistent ordering: newest first, then highest ID
  tickets = tickets.order(created_at: :desc, id: :desc)

  # Display results according to user role
  if Current.user.admin?

    case params[:view]
    when "created"
      @tickets = tickets
        .where(user_id: Current.user.id)
        .page(params[:page])
        .per(10)

    when "assigned"
      @tickets = tickets
        .where(assignee_id: Current.user.id)
        .page(params[:page])
        .per(10)

    else
      @tickets = tickets
        .page(params[:page])
        .per(10)
    end

  else

    @created_tickets = tickets
      .where(user_id: Current.user.id)
      .page(params[:created_page])
      .per(10)

    @assigned_tickets = tickets
      .where(assignee_id: Current.user.id)
      .page(params[:assigned_page])
      .per(10)

  end
end


  def show
  @ticket = visible_tickets.find(params[:id])

    if Current.user.admin?
      @available_assignees = User.where(role: "regular")
    end
  end

  def new
    @ticket = Ticket.new
  end

  def create
    @ticket = Current.user.tickets.new(ticket_params)
    @ticket.status = "Open"
    @ticket.priority = "Low" if @ticket.priority.blank?

    if @ticket.save
      redirect_to tickets_path, notice: "Ticket created successfully."
    else
      render :new, status: :unprocessable_entity
    end
  end
  
def assign
  @ticket = Ticket.find(params[:id])

  unless Current.user.admin?
    redirect_to ticket_path(@ticket), alert: "Not authorized."
    return
  end

  # Check whether the administrator selected a developer
  assignee_id = params[:assignee_id].presence

  # Find the selected user, if an ID was provided
  assignee = User.find_by(id: assignee_id, role: "regular") if assignee_id

  if assignee_id && assignee.nil?
    redirect_to ticket_path(@ticket), alert: "Invalid assignee."
    return
  end

  old_assignee = @ticket.assignee

  # Prevent unnecessary history records
  if old_assignee == assignee
    redirect_to ticket_path(@ticket),
                notice: "No assignment changes were made."
    return
  end

  begin
    ActiveRecord::Base.transaction do

      @ticket.update!(assignee: assignee)

      @ticket.ticket_histories.create!(
        user: Current.user,
        event_type: assignee.nil? ? "unassignment" : "assignment",
        old_value: old_assignee&.name || "Unassigned",
        new_value: assignee&.name || "Unassigned"
      )

    end

    if assignee.nil?
      redirect_to ticket_path(@ticket),
                  notice: "Ticket unassigned successfully."
    else
      redirect_to ticket_path(@ticket),
                  notice: "Ticket assigned successfully."
    end

  rescue ActiveRecord::RecordInvalid => e
    redirect_to ticket_path(@ticket),
                alert: e.record.errors.full_messages.to_sentence
  end
end




def reject
  @ticket = Ticket.find(params[:id])

  unless Current.user.admin?
    redirect_to ticket_path(@ticket), alert: "Not authorized."
    return
  end

  if @ticket.status.in?(%w[Closed Rejected])
    redirect_to ticket_path(@ticket), alert: "This ticket cannot be rejected."
    return
  end

  old_status = @ticket.status
  rejection_reason = params[:rejection_reason].presence

  begin
    ActiveRecord::Base.transaction do
      @ticket.update!(
        status: "Rejected",
        rejection_reason: rejection_reason
      )

      @ticket.ticket_histories.create!(
        user: Current.user,
        event_type: "rejection",
        old_value: old_status,
        new_value: rejection_reason.presence || "Rejected (no reason provided)"
      )
    end

    redirect_to ticket_path(@ticket),
                notice: "Ticket rejected successfully."

  rescue ActiveRecord::RecordInvalid => e
    redirect_to ticket_path(@ticket),
                alert: e.record.errors.full_messages.to_sentence
  end
end


def update_status
  @ticket = visible_tickets.find(params[:id])

  new_status = params.require(:ticket).permit(:status)[:status]

  unless status_change_authorized?(new_status)
    redirect_to ticket_path(@ticket), alert: "Not authorized."
    return
  end

  old_status = @ticket.status

  begin
    ActiveRecord::Base.transaction do
      @ticket.update!(status: new_status)

      @ticket.ticket_histories.create!(
        user: Current.user,
        event_type: "status",
        old_value: old_status,
        new_value: @ticket.status
      )
    end

    redirect_to ticket_path(@ticket),
                notice: "Ticket status updated successfully."

  rescue ActiveRecord::RecordInvalid => e
    redirect_to ticket_path(@ticket),
                alert: e.record.errors.full_messages.to_sentence
  end
end

  private

def visible_tickets
  if Current.user.admin?
    Ticket.all
  else
    Ticket.where(user_id: Current.user.id)
          .or(Ticket.where(assignee_id: Current.user.id))
  end
end

def ticket_params
  params.require(:ticket).permit(:title, :description, :priority)
end

def status_change_authorized?(new_status)
  case new_status
  when "In Progress", "Resolved"
    @ticket.assignee_id == Current.user.id

 when "Closed"
  @ticket.status == "Resolved" &&
    (@ticket.user_id == Current.user.id || Current.user.admin?)

  else
    false
  end
end
end