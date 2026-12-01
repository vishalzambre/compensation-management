module Api
  module V1
    class ExchangeRatesController < ApplicationController
      before_action :authorize_hr_manager!

      KEYS = %w[base_currency quote_currency rate as_of source].freeze

      def index
        scope = ExchangeRate.order(as_of: :desc, quote_currency: :asc)
        scope = scope.where(quote_currency: params[:quote_currency]) if params[:quote_currency].present?
        rates = scope.to_a
        if params[:as_of].present?
          as_of = Date.iso8601(params[:as_of])
          rates = rates.select { |rate| rate.as_of <= as_of }
            .group_by { |rate| [ rate.base_currency, rate.quote_currency ] }
            .map { |_pair, rows| rows.max_by(&:as_of) }
        end
        render json: { data: rates.map { |rate| rate_json(rate) } }
      end

      def create
        return if reject_unknown!(request_body, KEYS)
        return render json: error_body("validation_failed", "source must be manual."), status: :unprocessable_content unless request_body["source"] == "manual"

        rate = ExchangeRate.create!(request_body.symbolize_keys.merge(created_by: current_user))
        AuditLog.record!(
          actor: current_user,
          action: "exchange_rate.created",
          record: rate,
          changeset: { "quote_currency" => [ nil, rate.quote_currency ], "rate" => [ nil, rate.rate.to_s("F") ], "as_of" => [ nil, rate.as_of.iso8601 ] }
        )
        render json: { data: rate_json(rate) }, status: :created
      end

      private

      def rate_json(rate)
        {
          id: rate.id,
          base_currency: rate.base_currency,
          quote_currency: rate.quote_currency,
          rate: rate.rate.to_s("F"),
          as_of: rate.as_of.iso8601,
          source: rate.source
        }
      end
    end
  end
end
