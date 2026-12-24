
class ProfilesController < ApplicationController

  before_action :set_user

  def show
  end

  def edit
  end

  def update
    attributes = profile_params

    # Don't change the password if the fields are empty
    if attributes[:password].blank?
      attributes.delete(:password)
      attributes.delete(:password_confirmation)
    end

    if @user.update(attributes)
      redirect_to profile_path, notice: "Profile updated successfully."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  
  private

  def set_user
    @user = Current.user
  end

  def profile_params
    params.require(:user).permit(
      :name,
      :email,
      :password,
      :password_confirmation
    )
  end

end

