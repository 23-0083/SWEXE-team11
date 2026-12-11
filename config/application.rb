
require_relative "boot"

require "rails/all"

Bundler.require(*Rails.groups)

module SwexeTeam11
  class Application < Rails::Application
    config.load_defaults 8.1

    config.time_zone = "Tokyo"
    config.active_record.default_timezone = :utc
    config.api_only = false

    # 写真への直接アクセスを禁止
    config.active_storage.draw_routes = false
  end
end
