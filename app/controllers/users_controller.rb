
class UsersController < ApplicationController
  before_action :require_admin
  before_action :set_user, only: [
    :show, :edit, :update, :deactivate, :reactivate, :destroy
  ]

  def index
    @users = User.where(deleted_at: nil).order(:name)
  end

  def new
    @user = User.new
  end

  def create
    @user = User.new(user_params)

    if @user.save
      redirect_to users_path, notice: "User created successfully."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
  end

  def edit
  end

  def update
    new_role = user_params[:role]

    if @user.id == Current.user.id && new_role == "regular"
      redirect_to users_path,
                  alert: "You cannot remove your own administrator role."
      return
    end

    if @user.is_active? && @user.admin? && new_role == "regular" &&
       active_admin_count == 1
      redirect_to users_path,
                  alert: "At least one administrator must remain."
      return
    end

    if @user.update(user_params)
      role_name = @user.admin? ? "Administrator" : "Regular User"

      redirect_to users_path,
        notice: "#{@user.name}'s role has been updated to #{role_name} successfully."
    else
      redirect_to users_path,
        alert: @user.errors.full_messages.to_sentence
    end
  end

  def deactivate
    if @user.id == Current.user.id
      redirect_to users_path, alert: "You cannot deactivate your own account."
      return
    end

    if @user.is_active? && @user.admin? && active_admin_count == 1
      redirect_to users_path,
                  alert: "At least one active administrator must remain."
      return
    end

    if @user.is_active?
      ActiveRecord::Base.transaction do
        # Serialize with assignment changes before clearing tickets and disabling the account.
        @user.lock!
        # Keep tickets the user created; only remove their assignee relationship.
        unassign_tickets
        @user.update!(is_active: false, deactivated_at: Time.current)
        # Revoke existing browser sessions as well as preventing future logins.
        @user.sessions.destroy_all
      end
    end

    redirect_to users_path, notice: "#{@user.name}'s account has been deactivated."
  rescue ActiveRecord::RecordInvalid => e
    redirect_to users_path, alert: e.record.errors.full_messages.to_sentence
  end

  def reactivate
    if @user.is_active?
      redirect_to users_path, alert: "#{@user.name}'s account is already active."
      return
    end

    @user.update!(is_active: true, deactivated_at: nil)
    redirect_to users_path, notice: "#{@user.name}'s account has been reactivated."
  rescue ActiveRecord::RecordInvalid => e
    redirect_to users_path, alert: e.record.errors.full_messages.to_sentence
  end

  def destroy
    if @user.id == Current.user.id
      redirect_to users_path,
                  alert: "You cannot delete your own account."
      return
    end

    if @user.is_active? && @user.admin? && active_admin_count == 1
      redirect_to users_path,
                  alert: "At least one active administrator must remain."
      return
    end

    unassigned_ticket_titles = []
    # Keep an optional, trimmed explanation with the retained account identity.
    deletion_reason = params.permit(:deletion_reason)[:deletion_reason].to_s.strip.presence

    ActiveRecord::Base.transaction do
      @user.lock!
      # Retain this identity row as a tombstone so tickets preserve creator attribution.
      unassigned_ticket_titles = unassign_tickets
      @user.sessions.destroy_all
      @user.update!(
        email: "deleted-#{@user.id}@deleted.invalid",
        password: SecureRandom.hex(32),
        is_active: false,
        deactivated_at: Time.current,
        deleted_at: Time.current,
        deletion_reason: deletion_reason
      )
    end

    feedback = [ "#{@user.name}'s account has been deleted." ]
    feedback << "Deletion reason recorded: #{deletion_reason}." if deletion_reason
    # Report only titles returned after an assignment was successfully cleared.
    feedback.concat(
      unassigned_ticket_titles.map { |title| "Ticket '#{title}' has been unassigned." }
    )
    feedback << "Their tickets, comments, and history remain attributed to their name."

    redirect_to users_path, notice: feedback.join(" ")
  rescue ActiveRecord::RecordNotDestroyed, ActiveRecord::RecordInvalid => e
    redirect_to users_path, alert: e.message
  end

  private

  def active_admin_count
    User.where(role: "admin", is_active: true).count
  end

  def unassign_tickets
    tickets = @user.assigned_tickets
    unassigned_titles = []

    tickets.order(:id).lock.each do |ticket|
      old_assignee_name = ticket.assignee.name
      old_status = ticket.status
      new_status = old_status == "In Progress" ? "Open" : old_status

      ticket.update!(assignee: nil, status: new_status)

      
      # Attribute the assignment change to the admin, even if the account is later deleted.
      ticket.ticket_histories.create!(
        user: Current.user,
        event_type: "unassignment",
        old_value: old_assignee_name,
        new_value: "Unassigned"
      )
      if old_status == "In Progress"|| "Open"
        # Reopen work that cannot continue under a deleted assignee.
        ticket.ticket_histories.create!(
          user: Current.user,
          event_type: "status",
          old_value: old_status,
          new_value: new_status
        )
     
      end
      # Only report a ticket after its assignee relationship is actually cleared.
      unassigned_titles << ticket.title if ticket.assignee_id.nil?
    end

    unassigned_titles
  end

  def set_user
    @user = User.where(deleted_at: nil).find(params[:id])
  end

  def require_admin
    unless Current.user&.admin?
      redirect_to root_path, alert: "Not authorized."
    end
  end

  def user_params
    params.require(:user).permit(
      :name,
      :email,
      :password,
      :password_confirmation,
      :role
    )
  end
end
