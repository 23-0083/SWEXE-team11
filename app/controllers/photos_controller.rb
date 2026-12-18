
class PhotosController < ApplicationController
  before_action :require_admin

  def show
    card = Timecard.find(params[:id])

    photo = case params[:kind]
            when "clock_in"
              card.clock_in_photo
            when "clock_out"
              card.clock_out_photo
            else
              return head :not_found
            end

    return head :not_found unless photo.attached?

    response.headers["Cache-Control"] = "private, no-store"

    send_data photo.download,
              filename: photo.filename.to_s,
              type: "image/jpeg",
              disposition: "inline"
  end

  private

  def require_admin
    return if session[:admin_logged_in] == true

    head :forbidden
  end
end
