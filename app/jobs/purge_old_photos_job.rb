class PurgeOldPhotosJob < ApplicationJob
  queue_as :default

  def perform
    ActiveStorage::Attachment
      .where(record_type: "Timecard", name: %w[clock_in_photo clock_out_photo])
      .where("created_at <= ?", 30.days.ago)
      .find_each(&:purge)
  end
end
