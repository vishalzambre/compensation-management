module Api
  module V1
    class ReferenceDataController < ApplicationController
      before_action :authorize_hr_manager!

      def departments
        render json: { data: Department.order(:name).map { |row| { id: row.id, name: row.name } } }
      end

      def designations
        render json: { data: Designation.order(:name).map { |row| { id: row.id, name: row.name } } }
      end

      def countries
        render json: { data: Country.order(:name).map { |row| { code: row.code, name: row.name, default_currency: row.default_currency_code } } }
      end

      def currencies
        render json: {
          data: Currency.order(:code).map { |row|
            { code: row.code, name: row.name, minor_unit_exponent: row.minor_unit_exponent }
          }
        }
      end
    end
  end
end
