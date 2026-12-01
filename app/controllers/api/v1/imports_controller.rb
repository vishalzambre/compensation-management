module Api
  module V1
    class ImportsController < ApplicationController
      MAX_FILE_SIZE = 5.megabytes

      before_action :authorize_hr_manager!

      # Imports employees and their pay from an uploaded CSV inside the request.
      #
      # The file is refused before parsing when it is larger than MAX_FILE_SIZE,
      # because every row is validated and saved while the request is open.
      #
      # ==== Parameters
      # * +file+ - multipart upload with the columns in EmployeeCsv::IMPORT_HEADERS
      #
      # ==== Returns
      # 200 with +created+, +updated+, +failed+, and up to 100 row +errors+.
      # 422 when the file is missing, too large, missing columns, or not valid CSV.
      def create
        file = params[:file]
        if file.blank?
          return render json: error_body("validation_failed", "Choose a CSV file."), status: :unprocessable_content
        end
        if file.size > MAX_FILE_SIZE
          return render json: error_body("validation_failed", "The file is larger than 5 MB. Split it and import each part."), status: :unprocessable_content
        end

        result = EmployeeCsv.import(file.read, actor: current_user)
        render json: { data: result }
      rescue ArgumentError, CSV::MalformedCSVError => error
        render json: error_body("validation_failed", error.message), status: :unprocessable_content
      end
    end
  end
end
