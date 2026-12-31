class TicketsController < ApplicationController
  


def index
  @status_options = ["Open", "In Progress", "Resolved", "Closed", "Rejected"]
  @priority_options = ["Low", "Medium", "High"]
  if Current.user.admin? &&
     permitted_params[:view] == "assigned" &&
     permitted_params[:assignment] == "unassigned"
    @filter_alert = "Since the Unassigned Tickets filter is applied, Assigned to Me won't show tickets. Clear or change the assignment filter first."
  end

  # Browsing is shared across roles; update/assignment actions still enforce their own permissions.
  tickets = visible_tickets

  # Join users twice: once for creator and once for assignee
  tickets = tickets.joins(
    "LEFT JOIN users AS creators ON creators.id = tickets.user_id"
  ).joins(
    "LEFT JOIN users AS assignees ON assignees.id = tickets.assignee_id"
  )

  # Apply each dedicated search field independently so combined searches
  # narrow the result set instead of broadening it.
  ticket_id = permitted_params[:ticket_id].to_s.strip
  if ticket_id.present?
    if /\A\d+\z/.match?(ticket_id) && ticket_id.to_i <= 9_223_372_036_854_775_807
      tickets = tickets.where(id: ticket_id.to_i)
    else
      tickets = tickets.none
    end
  end

 {
    title: "tickets.title",
    description: "tickets.description"
  }.each do |parameter, column|

    value = permitted_params[parameter].to_s.strip
    next if value.blank?

    pattern = "%#{ActiveRecord::Base.sanitize_sql_like(value).downcase}%"

    tickets = tickets.where(
      "LOWER(#{column}) LIKE ?",
      pattern
    )
  end

  username = permitted_params[:username].presence || permitted_params[:name]
  if username.present?
    exact_username = username.to_s.strip.downcase
    tickets = tickets.where(
      "LOWER(creators.name) = :username
       OR LOWER(COALESCE(assignees.name, '')) = :username",
      username: exact_username
    )
  end

  # Keep accepting the previous combined-search query parameter for old URLs.
  if  permitted_params[:search].present?
    search_value = permitted_params[:search].strip
    search_term = "%#{ActiveRecord::Base.sanitize_sql_like(search_value).downcase}%"

    search_conditions = [
      "LOWER(tickets.title) LIKE :search
       OR LOWER(tickets.description) LIKE :search
       OR LOWER(creators.name) LIKE :search
       OR LOWER(creators.email) LIKE :search
       OR LOWER(COALESCE(assignees.name, '')) LIKE :search
       OR LOWER(COALESCE(assignees.email, '')) LIKE :search
       OR LOWER(tickets.priority) LIKE :search"
    ]
    search_arguments = { search: search_term }

    if /\A\d+\z/.match?(search_value)
      search_conditions.unshift("tickets.id = :ticket_id")
      search_arguments[:ticket_id] = search_value.to_i
    end

    tickets = tickets.where(search_conditions.join(" OR "), search_arguments)
  end

  # Filter by status
  if permitted_params[:status].present? && @status_options.include?(permitted_params[:status])
    tickets = tickets.where(status: params[:status])
  end

  # Filter by priority
  if permitted_params[:priority].present? && @priority_options.include?(permitted_params[:priority])
    tickets = tickets.where(priority: permitted_params[:priority])
  end

  # Filter by assignment status
  case permitted_params[:assignment]
  when "assigned"
    tickets = tickets.where.not(assignee_id: nil)

  when "unassigned"
    tickets = tickets.where(assignee_id: nil)
  end

  # Consistent ordering: newest first, then highest ID
  tickets = tickets.order(created_at: :desc, id: :desc)

  # Display results according to user role
  if Current.user.admin?

    case permitted_params[:view]
    when "created"
      @tickets = tickets
        .where(user_id: Current.user.id)
        .page(permitted_params[:page])
        .per(10)

    when "assigned"
      @tickets = tickets
        .where(assignee_id: Current.user.id)
        .page(permitted_params[:page])
        .per(10)

    else
      @tickets = tickets
        .page(permitted_params[:page])
        .per(10)
    end

  else

    @user_view = %w[created assigned].include?(permitted_params[:view]) ? permitted_params[:view] : "all"
    tickets = tickets.where(user_id: Current.user.id) if @user_view == "created"
    tickets = tickets.where(assignee_id: Current.user.id) if @user_view == "assigned"
    @tickets = tickets.page(permitted_params[:page]).per(10)

  end
end


  def show
  @ticket = visible_tickets.find(params[:id])

    if Current.user.admin?
      @available_assignees = User.where(role: "regular", is_active: true)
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

  assignee_id = params[:assignee_id].presence
  invalid_assignee = false
  no_changes = false
  assignee = nil

  begin
    ActiveRecord::Base.transaction do
      assignee = User.lock.find_by(
        id: assignee_id,
        role: "regular",
        is_active: true
      ) if assignee_id

      if assignee_id && assignee.nil?
        invalid_assignee = true
        next
      end

      old_assignee = @ticket.assignee
      if old_assignee == assignee
        no_changes = true
        next
      end

      @ticket.update!(assignee: assignee)

      @ticket.ticket_histories.create!(
        user: Current.user,
        event_type: assignee.nil? ? "unassignment" : "assignment",
        old_value: old_assignee&.name || "Unassigned",
        new_value: assignee&.name || "Unassigned"
      )

    end

    if invalid_assignee
      redirect_to ticket_path(@ticket), alert: "Invalid assignee."
      return
    end

    if no_changes
      redirect_to ticket_path(@ticket),
                  notice: "No assignment changes were made."
      return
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
  Ticket.all
end

def ticket_params
  params.require(:ticket).permit(
    :title,
    :description,
    :priority
  )
end

def permitted_params
  params.permit(
    :view,
    :filters_open,
    :commit,
    :assignment,
    :ticket_id,
    :title,
    :description,
    :status,
    :priority,
    :username,
    :name,
    :search,
    :page
  )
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