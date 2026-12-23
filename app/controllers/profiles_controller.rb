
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

    def deactivate
  if @user.admin? &&
     User.where(role: "admin", is_active: true).count == 1

    redirect_to profile_path,
                alert: "You cannot deactivate the last active administrator."
    return
  end

  @user.update!(
    is_active: false,
    deactivated_at: Time.current
  )

  # Invalidate all sessions belonging to this user
  @user.sessions.destroy_all

  # Clear the current session and cookie
  Current.session = nil
  cookies.delete(:session_id)

  redirect_to new_session_path,
              notice: "Your account has been deactivated successfully."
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

