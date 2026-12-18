require "test_helper"

class AdminWorkflowTest < ActionDispatch::IntegrationTest
  setup do
    @old_passcode = ENV["ADMIN_PASSCODE"]
    ENV["ADMIN_PASSCODE"] = "test-admin-1234"
    @employee = Employee.create!(
      employee_code: "admin-test",
      name: "テストスタッフ",
      pin: "1234"
    )
    @card = @employee.timecards.create!(
      work_date: Date.current,
      clock_in: Time.current,
      break_minutes: 0
    )
  end

  teardown do
    ENV["ADMIN_PASSCODE"] = @old_passcode
  end

  test "admin login update delete and logout" do
    get admin_login_path
    assert_response :success

    post admin_login_path, params: { passcode: "wrong" }
    assert_response :unprocessable_entity

    patch timecard_path(@card), params: {
      timecard: { note: "unauthorized" }
    }
    assert_response :redirect
    assert_not_equal "unauthorized", @card.reload.note

    post admin_login_path, params: { passcode: "test-admin-1234" }
    assert_redirected_to timecards_path

    patch timecard_path(@card), params: {
      timecard: { note: "動作確認" }
    }
    assert_redirected_to timecards_path
    assert_equal "動作確認", @card.reload.note

    assert_difference("Timecard.count", -1) do
      delete timecard_path(@card)
    end

    delete admin_logout_path
    assert_redirected_to root_path

    get timecards_path
    assert_response :success
  end
end
