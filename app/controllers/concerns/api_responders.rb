# frozen_string_literal: true

module ApiResponders
  extend ActiveSupport::Concern

  private

  def render_success(data: nil, message: nil, status: :ok, meta: {})
    response = { success: true }
    response[:message] = message if message.present?
    response[:data] = data unless data.nil?
    response[:meta] = meta if meta.any?

    render json: response, status: status
  end

  def render_error(message: "An error occurred", status: :unprocessable_content, errors: nil)
    response = {
      success: false,
      message: message
    }
    response[:errors] = errors if errors.present?

    render json: response, status: status
  end
end
