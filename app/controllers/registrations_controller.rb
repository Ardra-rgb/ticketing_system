class RegistrationsController < ApplicationController
  allow_unauthenticated_access only: %i[new create]
  
  def create
  @user = User.new(user_params)
  @user.role = "regular"
  @user.is_active = true
  @user.deactivated_at = nil

  if @user.save
    redirect_to new_session_path,
      notice: "Account created successfully, please log in."
  else
    render :new, status: :unprocessable_entity
  end
end

  def new
   @user = User.new
  end
  def create
   @user = User.new(user_params)
   @user.role = "regular"
 
   if @user.save
     redirect_to new_session_path,
        notice: "account created successfully, please log in"
   else 
     render :new, status: :unprocessable_entity
   end
end
private
  def user_params
    params.require(:user).permit(
      :name,
      :email,
      :password,
      :password_confirmation
    )
  end
end

