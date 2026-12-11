
require "test_helper"

class PhotosControllerTest < ActionDispatch::IntegrationTest
  test "未ログイン状態では出勤写真を閲覧できない" do
    get timecard_photo_path(id: 1, kind: "clock_in")
    assert_response :forbidden
  end

  test "未ログイン状態では退勤写真を閲覧できない" do
    get timecard_photo_path(id: 1, kind: "clock_out")
    assert_response :forbidden
  end
end
