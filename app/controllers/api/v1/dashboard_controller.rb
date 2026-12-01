module Api
  module V1
    class DashboardController < ApplicationController
      before_action :authorize_hr_manager!

      def show
        value = params[:employment_status].presence || "employed"
        unless CompensationReport::POPULATIONS.key?(value)
          return render json: error_body("validation_failed", "employment_status is invalid."), status: :unprocessable_content
        end

        render json: { data: CompensationReport.call(as_of: as_of, population: value) }
      end

      private

      def as_of
        params[:as_of].present? ? Date.iso8601(params[:as_of]) : Date.current
      end
    end
  end
end
