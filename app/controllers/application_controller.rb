# frozen_string_literal: true

class ApplicationController < ActionController::API
  include ActionController::Flash
  include ApiResponders
  include Pagy::Method
  include Pundit::Authorization
  include Sortable
  include Rails.application.routes.url_helpers

  rescue_from Pagy::OptionError, with: :handle_pagy_option_error
  rescue_from Pundit::NotAuthorizedError, with: :handle_unauthorized_action
  rescue_from ActiveRecord::ReadOnlyRecord, with: :handle_readonly_record

  private

  def pagination_params
    params.slice(:page, :per_page).permit(:page, :per_page).tap do |p|
      p[:page] = [ p[:page].to_i, 1 ].max if p[:page].present?
      p[:per_page] = [ [ p[:per_page].to_i, 100 ].min, 1 ].max if p[:per_page].present?
    end
  end

  def pagy_metadata(pagy)
    {
      current_page: pagy.page,
      total_pages: pagy.pages,
      total_count: pagy.count,
      per_page: pagy.limit,
      prev_page: pagy.previous,
      next_page: pagy.next,
      first_page: 1,
      last_page: pagy.pages,
      from: pagy.from,
      to: pagy.to
    }
  end

  def handle_pagy_option_error(exception)
    render json: {
      success: false,
      message: "Invalid pagination options: #{exception.message}",
      errors: [ exception.message ]
    }, status: :bad_request
  end

  def handle_unauthorized_action(_exception)
    render_error(message: "You are not authorized to perform this action.", status: :forbidden)
  end

  def handle_readonly_record
    render_error(message: "This record cannot be modified.", status: :unprocessable_content)
  end
end
