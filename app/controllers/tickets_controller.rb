class TicketsController < ApplicationController
  def index
  if Current.user.admin?
    @tickets = Ticket.all.order(:id)
  else
    @created_tickets = Current.user.tickets.order(:id)
    @assigned_tickets = Current.user.assigned_tickets.order(:id)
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

    if @ticket.save
      redirect_to tickets_path, notice: "Ticket created successfully."
    else
      render :new, status: :unprocessable_entity
    end
  end
  def assign
    @ticket = Ticket.find(params[:id])
    puts "========== ASSIGN ACTION CALLED =========="
    puts "PARAMETERS: #{params.inspect}"
    puts "========== ASSIGN ACTION CALLED =========="
    puts "PARAMETERS: #{params.inspect}"

    unless Current.user.admin?
      redirect_to ticket_path(@ticket), alert: "Not authorized."
      return
    end

    assignee = User.find_by(id: params[:assignee_id], role: "regular")

    if assignee.nil?
      redirect_to ticket_path(@ticket), alert: "Invalid assignee."
      return
    end

    old_assignee = @ticket.assignee
    
  
    begin
      ActiveRecord::Base.transaction do
         
        puts "PARAMETERS: #{@ticket.update!(assignee: assignee)}"
         
        @ticket.ticket_histories.create!(
          user: Current.user,
          event_type: "assignment",
          old_value: old_assignee&.name || "Not assigned",
          new_value: assignee.name
        )
      end

      redirect_to ticket_path(@ticket), notice: "Ticket assigned successfully."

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