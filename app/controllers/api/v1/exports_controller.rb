module Api
  module V1
    class ExportsController < ApplicationController
      before_action :authorize_hr_manager!

      def show
        query = EmployeeQuery.new(params)
        response.headers["Content-Type"] = "text/csv"
        response.headers["Content-Disposition"] = "attachment; filename=\"employees.csv\""
        self.response_body = EmployeeCsv.export(query)
      end
    end
  end
end
