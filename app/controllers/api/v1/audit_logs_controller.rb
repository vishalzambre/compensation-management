module Api
  module V1
    class AuditLogsController < ApplicationController
      include Paginates

      before_action :authorize_hr_manager!

      def index
        scope = AuditLog.includes(:actor).order(created_at: :desc)
        scope = scope.where(employee_id: params[:employee_id]) if params[:employee_id].present?
        pagy, records = paginate(scope)
        render json: {
          data: records.map { |log| audit_json(log) },
          meta: pagination_meta(pagy)
        }
      end

      private

      def audit_json(log)
        {
          id: log.id,
          action: log.action,
          actor: log.actor && { id: log.actor_id, name: log.actor.name },
          record_type: log.record_type,
          record_id: log.record_id,
          employee_id: log.employee_id,
          changeset: log.changeset,
          created_at: log.created_at.utc.iso8601
        }
      end
    end
  end
end
