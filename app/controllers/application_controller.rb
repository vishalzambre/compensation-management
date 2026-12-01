class ApplicationController < ActionController::API
  include ActionController::Cookies
  include Devise::Controllers::Helpers
  include CanCan::ControllerAdditions

  before_action :authenticate_user!

  rescue_from CanCan::AccessDenied do
    render json: error_body("forbidden", "You are not allowed to do that."), status: :forbidden
  end

  rescue_from ActiveRecord::RecordNotFound do
    render json: error_body("not_found", "Record not found."), status: :not_found
  end

  rescue_from ActiveRecord::RecordInvalid do |error|
    render json: {
      error: {
        code: "validation_failed",
        message: "#{error.record.model_name.human} is invalid.",
        details: error.record.errors.map { |entry| { field: entry.attribute.to_s, message: entry.message } }
      }
    }, status: :unprocessable_content
  end

  rescue_from EmployeeQuery::CurrencyRequired do
    render json: error_body("currency_required", "Choose one currency before sorting by salary."), status: :unprocessable_content
  end

  rescue_from Date::Error do
    render json: error_body("validation_failed", "Date is invalid."), status: :unprocessable_content
  end

  private

  def authenticate_user!
    return if current_user.present?

    render json: error_body("unauthenticated", "Sign in required."), status: :unauthorized
  end

  def authorize_hr_manager!
    authorize! :manage, :all
  end

  def error_body(code, message, details = [])
    { error: { code: code, message: message, details: details } }
  end

  def reject_unknown!(payload, allowed)
    unknown = payload.keys.map(&:to_s) - allowed.map(&:to_s)
    return false if unknown.empty?

    render json: {
      error: {
        code: "validation_failed",
        message: "Request contains unknown fields.",
        details: unknown.map { |field| { field: field, message: "is not allowed" } }
      }
    }, status: :unprocessable_content
    true
  end

  def request_body
    request.request_parameters
  end
end
