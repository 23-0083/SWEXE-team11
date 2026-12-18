require "test_helper"
require "stringio"

class PurgeOldPhotosJobTest < ActiveJob::TestCase
  test "期限切れ写真だけを削除し勤務履歴を保持する" do
    employee = Employee.create!(employee_code: "retention-test", name: "テスト", pin: "1234")
    card = employee.timecards.create!(work_date: Date.current, clock_in: Time.current, break_minutes: 0)
    card.clock_in_photo.attach(io: StringIO.new("old test data"), filename: "old.txt", content_type: "text/plain")
    card.clock_out_photo.attach(io: StringIO.new("new test data"), filename: "new.txt", content_type: "text/plain")
    card.clock_in_photo.attachment.update!(created_at: 30.days.ago)
    card.clock_out_photo.attachment.update!(created_at: 29.days.ago)
    old_blob_id = card.clock_in_photo.blob.id

    assert_no_difference "Timecard.count" do
      PurgeOldPhotosJob.perform_now
    end

    card.reload
    assert_not card.clock_in_photo.attached?
    assert card.clock_out_photo.attached?
    assert_not ActiveStorage::Blob.exists?(old_blob_id)
    assert card.clock_in.present?
  end
end
