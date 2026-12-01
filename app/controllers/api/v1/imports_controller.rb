module Api
  module V1
    class ImportsController < ApplicationController
      before_action :authorize_hr_manager!

      def create
        if params[:file].blank?
          return render json: error_body("validation_failed", "Choose a CSV file."), status: :unprocessable_entity
        end

        result = EmployeeCsv.import(params[:file].read, actor: current_user)
        render json: { data: result }
      rescue ArgumentError, CSV::MalformedCSVError => error
        render json: error_body("validation_failed", error.message), status: :unprocessable_entity
      end
    end
  end
end
