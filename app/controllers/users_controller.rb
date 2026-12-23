
class UsersController < ApplicationController
  before_action :require_admin
  before_action :set_user, only: [:show, :edit, :update, :destroy]

  def index
    @users = User.order(:name)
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

    if @user.admin? && new_role == "regular" &&
       User.where(role: "admin").count == 1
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

  def destroy
    if @user.id == Current.user.id
      redirect_to users_path, alert: "You cannot delete your own account."
      return
    end

    if @user.admin? && User.where(role: "admin").count == 1
      redirect_to users_path,
                  alert: "At least one administrator must remain."
      return
    end

    @user.destroy
    redirect_to users_path, notice: "User deleted successfully."
  end

  private

  def set_user
    @user = User.find(params[:id])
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
