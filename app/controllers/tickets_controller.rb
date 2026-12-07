class TicketsController < ApplicationController
  def index
    @tickets = visible_tickets
  end

  def show
    @ticket = visible_tickets.find(params[:id])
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
end