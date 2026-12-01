module Api
  module V1
    class SessionsController < ApplicationController
      skip_before_action :authenticate_user!, only: :create

      def create
        return if reject_unknown!(request_body, %w[email password])

        user = User.find_by(email: request_body["email"])
        if user&.valid_password?(request_body["password"].to_s)
          sign_in(user)
          render json: { data: user_json(user) }
        else
          render json: error_body("unauthenticated", "Invalid email or password."), status: :unauthorized
        end
      end

      def show
        render json: { data: user_json(current_user) }
      end

      def destroy
        sign_out(current_user)
        head :no_content
      end

      private

      def user_json(user)
        { id: user.id, email: user.email, name: user.name, role: user.role }
      end
    end
  end
end
