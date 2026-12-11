require "test_helper"
require "base64"
require "csv"

class TimecardWorkflowTest < ActionDispatch::IntegrationTest
  setup do
    @employee = Employee.create!(employee_code: "workflow-test", name: "結合テスト", pin: "1234")
    # サーバーのJPEGヘッダー検査用の疑似データ。実カメラの試験ではない。
    @photo = "data:image/jpeg;base64," + Base64.strict_encode64("\xFF\xD8\xFF\xD9".b)
  end

  test "出勤から休憩と退勤を経て勤務履歴とCSVに反映される" do
    travel_to Time.zone.local(2026, 12, 11, 9, 0) do
      assert_difference "Timecard.count", 1 do
        punch("clock_in", camera_consent: "1", photo_data: @photo)
      end
      card = @employee.timecards.find_by!(work_date: Date.current)
      assert card.clock_in_photo.attached?
      assert_no_difference "Timecard.count" do
        punch("clock_in", camera_consent: "1", photo_data: @photo)
      end
      travel_to Time.zone.local(2026, 12, 11, 10, 0)
      punch("break_start", break_minutes: 15)
      assert card.reload.on_break?
      travel_to Time.zone.local(2026, 12, 11, 10, 5)
      punch("break_end")
      assert_not card.reload.on_break?
      assert_equal 5, card.break_minutes
      punch("clock_out")
      assert_nil card.reload.clock_out
      travel_to Time.zone.local(2026, 12, 11, 11, 0)
      punch("clock_out", camera_consent: "1", photo_data: @photo)
      assert card.reload.clock_out_photo.attached?
      assert_equal 115, card.work_minutes

      get timecards_path, params: { month: "2026-12", employee_id: @employee.id }
      assert_response :success
      assert_includes response.body, @employee.name
      get timecards_path(format: :csv), params: { month: "2026-12", employee_id: @employee.id }
      assert_response :success
      rows = CSV.parse(response.body.force_encoding("UTF-8").delete_prefix("\uFEFF"))
      assert_equal 2, rows.size
      assert_equal @employee.employee_code, rows[1][1]
      assert_equal "115", rows[1][6]

      get timecard_photo_path(card, "clock_in")
      assert_response :forbidden
      get timecard_photo_path(card, "clock_out")
      assert_response :forbidden
      assert_no_difference "Timecard.count" do
        delete timecard_path(card)
      end
      assert_response :redirect
    end
  end

  test "不正PINと写真なしの出勤を拒否する" do
    assert_no_difference "Timecard.count" do
      punch("clock_in", pin: "9999", camera_consent: "1", photo_data: @photo)
      punch("clock_in")
      punch("clock_in", camera_consent: "0", photo_data: @photo)
    end
  end

  test "予定終了時刻を過ぎた休憩を勤務状況取得時に確定する" do
    travel_to Time.zone.local(2026, 12, 11, 10, 0) do
      punch("clock_in", camera_consent: "1", photo_data: @photo)
      card = @employee.timecards.find_by!(work_date: Date.current)
      punch("break_start", break_minutes: 15)
      travel_to Time.zone.local(2026, 12, 11, 10, 20)
      get punch_status_path
      assert_response :success
      assert_not card.reload.on_break?
      assert_equal 15, card.break_minutes
    end
  end

  private

  def punch(action, **extra)
    post punch_path, params: { employee_code: @employee.employee_code, pin: "1234", action_type: action }.merge(extra)
    assert_redirected_to root_path
  end
end
