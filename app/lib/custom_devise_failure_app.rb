# frozen_string_literal: true

class CustomDeviseFailureApp < Devise::FailureApp
  def respond
    if attempted_path.start_with?("/api/v2/")
      json_v2_error_response
    else
      json_error_response
    end
  end

  def json_error_response
    self.status = 401
    self.content_type = "application/json"
    self.response_body = { success: false, message: i18n_message }.to_json
  end

  def json_v2_error_response
    self.status = 401
    self.content_type = "application/json"
    self.response_body = {
      data: nil,
      meta: {},
      errors: [ { code: "unauthorized", message: i18n_message } ]
    }.to_json
  end
end
