module Api
  module V1
    class OrganizationSettingsController < ApplicationController
      before_action :authorize_hr_manager!

      KEYS = %w[reporting_currency default_weeks_per_year default_weekly_hours].freeze

      def show
        render json: { data: setting_json(OrganizationSetting.current) }
      end

      def update
        return if reject_unknown!(request_body, KEYS)

        setting = OrganizationSetting.current
        before = setting_json(setting)
        setting.update!(request_body.symbolize_keys)
        AuditLog.record!(
          actor: current_user,
          action: "organization_settings.updated",
          record: setting,
          changeset: {
            "reporting_currency" => [ before[:reporting_currency], setting.reporting_currency ],
            "default_weeks_per_year" => [ before[:default_weeks_per_year], setting.default_weeks_per_year.to_s("F") ],
            "default_weekly_hours" => [ before[:default_weekly_hours], setting.default_weekly_hours.to_s("F") ]
          }.select { |_key, (was, now)| was != now }
        )
        render json: { data: setting_json(setting) }
      end

      private

      def setting_json(setting)
        {
          reporting_currency: setting.reporting_currency,
          default_weeks_per_year: setting.default_weeks_per_year.to_s("F"),
          default_weekly_hours: setting.default_weekly_hours.to_s("F")
        }
      end
    end
  end
end
