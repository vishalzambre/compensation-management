module Api
  module V1
    class AuditLogsController < ApplicationController
      before_action :authorize_hr_manager!

      def index
        scope = AuditLog.includes(:actor).order(created_at: :desc)
        scope = scope.where(employee_id: params[:employee_id]) if params[:employee_id].present?
        page = [ params.fetch(:page, 1).to_i, 1 ].max
        per_page = params.fetch(:per_page, 25).to_i
        per_page = 25 if per_page <= 0
        per_page = 100 if per_page > 100
        total = scope.count
        records = scope.offset((page - 1) * per_page).limit(per_page)
        render json: {
          data: records.map { |log| audit_json(log) },
          meta: { page: page, per_page: per_page, total_count: total, total_pages: total.zero? ? 0 : (total.to_f / per_page).ceil }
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
