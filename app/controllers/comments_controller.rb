
class CommentsController < ApplicationController
  def create
    @ticket = visible_tickets.find(params[:ticket_id])

    @comment = @ticket.comments.new(comment_params)
    @comment.user = Current.user

    if @comment.save
      redirect_to ticket_path(@ticket),
                  notice: "Comment added successfully."
    else
      redirect_to ticket_path(@ticket),
                  alert: @comment.errors.full_messages.to_sentence
    end
  end

  private

  def visible_tickets
    if Current.user.admin?
      Ticket.all
    else
      Ticket.where(
        "user_id = :user_id OR assignee_id = :user_id",
        user_id: Current.user.id
      )
    end
  end

  def comment_params
    params.require(:comment).permit(:content)
  end
end
