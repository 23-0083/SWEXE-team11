
require "base64"
require "stringio"

class PunchesController < ApplicationController
  before_action :authenticate_employee, only: [:create]

  def index
    finish_expired_breaks
    load_today_timecards
  end

  def status
    finish_expired_breaks
    load_today_timecards

    render partial: "status_table", layout: false
  end

  def create
    case params[:action_type]
    when "clock_in"
      clock_in
    when "clock_out"
      clock_out
    when "break_start"
      break_start
    when "break_end"
      break_end
    else
      redirect_to root_path, alert: "不正な操作です"
    end
  end

  private

  # スタッフ認証
  def authenticate_employee
    @employee = Employee.find_by(
      employee_code: params[:employee_code].to_s
    )

    unless @employee&.authenticate_pin(params[:pin].to_s)
      redirect_to root_path,
                  alert: "スタッフIDまたはPINが正しくありません"
      return
    end
  end

  # 本日の勤務記録
  def load_today_timecards
    @timecards = Timecard.includes(:employee)
                         .where(work_date: Date.current)
                         .order("employees.employee_code")
                         .references(:employee)
  end

  # 休憩の自動終了
  def finish_expired_breaks
    Timecard.where(clock_out: nil)
            .where("break_until <= ?", Time.current)
            .find_each do |card|
      card.with_lock do
        card.finish_break! if card.on_break? &&
                              card.break_until <= Time.current
      end
    end
  end

  # 出勤
  def clock_in
    image_data = decode_photo

    unless image_data
      redirect_to root_path,
                  alert: "出勤にはカメラ撮影が必要です"
      return
    end

    card = @employee.timecards.find_or_initialize_by(
      work_date: Date.current
    )

    if card.persisted?
      redirect_to root_path,
                  alert: "本日はすでに出勤済みです"
      return
    end

    begin
      Timecard.transaction do
        card.assign_attributes(
          clock_in: Time.current,
          break_minutes: 0
        )

        save_photo!(card, :clock_in_photo, image_data)
        card.save!
      end

      redirect_to root_path,
                  notice: "#{@employee.name}さんの出勤を記録しました（写真保存済み）"

    rescue StandardError => e
      Rails.logger.error("出勤処理エラー: #{e.class}")

      redirect_to root_path,
                  alert: "出勤処理に失敗しました。管理者に確認してください"
    end
  end

  # 退勤
  def clock_out
    card = today_card
    return unless card

    image_data = decode_photo

    unless image_data
      redirect_to root_path,
                  alert: "退勤にはカメラ撮影が必要です"
      return
    end

    already_finished = false

    begin
      card.with_lock do
        if card.clock_out.present?
          already_finished = true
        else
          card.finish_break! if card.on_break?

          card.clock_out = Time.current

          save_photo!(card, :clock_out_photo, image_data)
          card.save!
        end
      end

      if already_finished
        redirect_to root_path,
                    alert: "すでに退勤済みです"
      else
        redirect_to root_path,
                    notice: "#{@employee.name}さんの退勤を記録しました（写真保存済み）"
      end

    rescue StandardError => e
      Rails.logger.error("退勤処理エラー: #{e.class}")

      redirect_to root_path,
                  alert: "退勤処理に失敗しました。管理者に確認してください"
    end
  end

  # 休憩開始
  def break_start
    card = today_card
    return unless card

    minutes = params[:break_minutes].to_i

    unless [5, 15, 30, 45, 60].include?(minutes)
      redirect_to root_path,
                  alert: "休憩時間が不正です"
      return
    end

    error_message = nil

    card.with_lock do
      if card.clock_out.present?
        error_message = "退勤後は休憩できません"
      else
        if card.on_break? &&
           card.break_until <= Time.current
          card.finish_break!
        end

        if card.on_break?
          error_message = "すでに休憩中です"
        else
          now = Time.current

          card.update!(
            break_started_at: now,
            break_until: now + minutes.minutes
          )
        end
      end
    end

    if error_message
      redirect_to root_path, alert: error_message
    else
      redirect_to root_path,
                  notice: "#{@employee.name}さんの休憩を開始しました"
    end
  end

  # 休憩終了
  def break_end
    card = today_card
    return unless card

    finished = false

    card.with_lock do
      if card.clock_out.blank? && card.on_break?
        card.finish_break!
        finished = true
      end
    end

    if finished
      redirect_to root_path,
                  notice: "#{@employee.name}さんの休憩を終了しました"
    else
      redirect_to root_path,
                  alert: "現在休憩中ではありません"
    end
  end

  # 本日の勤務記録を取得
  def today_card
    card = @employee.timecards.find_by(
      work_date: Date.current
    )

    unless card
      redirect_to root_path,
                  alert: "先に出勤してください"
    end

    card
  end

  # 撮影画像の検証
  def decode_photo
    return nil unless params[:camera_consent] == "1"

    photo_data = params[:photo_data].to_s

    return nil if photo_data.blank?
    return nil if photo_data.bytesize > 2_800_000

    prefix = "data:image/jpeg;base64,"

    return nil unless photo_data.start_with?(prefix)

    image_data = Base64.strict_decode64(
      photo_data.delete_prefix(prefix)
    )

    return nil if image_data.bytesize > 2.megabytes
    return nil unless image_data.start_with?("\xFF\xD8\xFF".b)

    image_data

  rescue ArgumentError
    nil
  end

  # 撮影画像の保存
  def save_photo!(card, attachment_name, image_data)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(image_data),
      filename: "#{attachment_name}_#{SecureRandom.uuid}.jpg",
      content_type: "image/jpeg"
    )

    card.public_send(attachment_name).attach(blob)
  end
end
