module Api
  module V1
    class CompensationsController < ApplicationController
      include CompensationJson

      before_action :authorize_hr_manager!

      REVISION_KEYS = %w[amount currency pay_frequency weekly_hours weeks_per_year effective_on].freeze
      CORRECTION_KEYS = %w[amount currency pay_frequency weekly_hours weeks_per_year].freeze

      def index
        employee = Employee.find(params[:employee_id])
        records = employee.compensation_records.order(effective_on: :desc)
        render json: { data: records.map { |record| compensation_json(record) } }
      end

      def create
        return if reject_unknown!(request_body, REVISION_KEYS)

        employee = Employee.find(params[:employee_id])
        result = employee.revise_compensation!(compensation_attributes(request_body), actor: current_user)
        render json: { data: { record: compensation_json(result[:record]), superseded: superseded_json(result[:superseded]) } }, status: :created
      end

      def corrections
        return if reject_unknown!(request_body, CORRECTION_KEYS)

        employee = Employee.find(params[:employee_id])
        record = employee.compensation_records.find(params[:id])
        corrected = employee.correct_compensation!(record, compensation_attributes(request_body).except(:effective_on), actor: current_user)
        render json: { data: compensation_json(corrected) }
      end

      private

      def superseded_json(record)
        return if record.nil?

        {
          id: record.id,
          effective_on: record.effective_on.iso8601,
          superseded_on: record.superseded_on.iso8601
        }
      end
    end
  end
end
