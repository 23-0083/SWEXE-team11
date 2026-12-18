class AdminSessionsController < ApplicationController
  def new
  end

  def create
    expected = ENV["ADMIN_PASSCODE"].to_s
    supplied = params[:passcode].to_s

    if expected.present? && ActiveSupport::SecurityUtils.secure_compare(expected, supplied)
      reset_session
      session[:admin_logged_in] = true
      redirect_to timecards_path, notice: "管理者としてログインしました"
    else
      flash.now[:alert] = "パスコードが正しくありません"
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    reset_session
    redirect_to root_path, notice: "ログアウトしました", status: :see_other
  end
end
