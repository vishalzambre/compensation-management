module Api
  module V1
    class EmployeesController < ApplicationController
      include CompensationJson

      before_action :authorize_hr_manager!
      before_action :validate_status, only: :index

      CREATE_KEYS = %w[employee_code first_name last_name email department_id designation_id country_code joined_on status compensation].freeze
      UPDATE_KEYS = %w[first_name last_name email department_id designation_id country_code joined_on status].freeze
      COMPENSATION_KEYS = %w[amount currency pay_frequency weekly_hours weeks_per_year effective_on].freeze

      def index
        query = EmployeeQuery.new(params)
        records, meta = query.page_records
        preload_employees(records)
        compensations = query.compensations_for(records)
        render json: {
          data: records.map { |employee| employee_json(employee, compensations[employee.id]) },
          meta: meta
        }
      end

      def show
        employee = Employee.includes(:department, :designation, :country).find(params[:id])
        compensation = employee.compensation_records.in_force_on(Date.current).first
        render json: {
          data: employee_json(employee, compensation, compensation_count: employee.compensation_records.count)
        }
      end

      def create
        payload = request_body
        return if reject_unknown!(payload, CREATE_KEYS)

        compensation = payload["compensation"]
        return if compensation && reject_unknown!(compensation, COMPENSATION_KEYS)

        attributes = payload.except("compensation").symbolize_keys
        attributes[:compensation] = compensation_attributes(compensation) if compensation
        employee = Employee.create_with_optional_compensation!(attributes, actor: current_user)
        employee = Employee.includes(:department, :designation, :country).find(employee.id)
        current = employee.compensation_records.in_force_on(Date.current).first
        render json: { data: employee_json(employee, current) }, status: :created
      end

      def update
        return if reject_unknown!(request_body, UPDATE_KEYS)

        employee = Employee.find(params[:id])
        employee.update_identity!(request_body.symbolize_keys, actor: current_user)
        employee = Employee.includes(:department, :designation, :country).find(employee.id)
        compensation = employee.compensation_records.in_force_on(Date.current).first
        render json: { data: employee_json(employee, compensation) }
      end

      private

      def validate_status
        return if params[:status].blank? || Employee::STATUSES.include?(params[:status])

        render json: error_body("validation_failed", "Status is invalid."), status: :unprocessable_content
      end
    end
  end
end
