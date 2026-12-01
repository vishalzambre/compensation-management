module Api
  module V1
    class AnalyticsController < ApplicationController
      before_action :authorize_hr_manager!

      def show
        unless CompensationReport::GROUP_COLUMNS.key?(params[:group_by])
          return render json: error_body("validation_failed", "group_by must be country, department, or designation."), status: :unprocessable_content
        end

        value = params[:employment_status].presence || "employed"
        unless CompensationReport::POPULATIONS.key?(value)
          return render json: error_body("validation_failed", "employment_status is invalid."), status: :unprocessable_content
        end

        report = CompensationReport.new(as_of: as_of, population: value)
        render json: { data: report.groups(group_by: params[:group_by], currency: params[:currency].presence) }
      end

      private

      def as_of
        params[:as_of].present? ? Date.iso8601(params[:as_of]) : Date.current
      end
    end
  end
end
