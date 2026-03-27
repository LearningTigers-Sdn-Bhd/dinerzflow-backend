# frozen_string_literal: true

module RequestAuthenticator
  extend ActiveSupport::Concern

  VALID_AUTH_MODES = %i[jwt_only api_key_only jwt_or_api_key].freeze

  included do
    class_attribute :request_auth_mode, instance_accessor: false, default: :jwt_only
    before_action :authenticate_request!
  end

  class_methods do
    def auth_mode(mode)
      mode = mode.to_sym
      raise ArgumentError, "Invalid auth mode: #{mode}" unless VALID_AUTH_MODES.include?(mode)

      self.request_auth_mode = mode
    end
  end

  private

  def authenticate_request!
    @current_api_key = nil
    @current_api_user = nil
    @current_auth_mode = nil

    case self.class.request_auth_mode
    when :jwt_only
      authenticate_with_jwt!
    when :api_key_only
      authenticate_with_api_key!
    when :jwt_or_api_key
      authenticate_with_jwt_or_api_key!
    else
      raise ArgumentError, "Unsupported auth mode: #{self.class.request_auth_mode}"
    end
  end

  def authenticate_with_jwt!
    authenticate_user!
    return false if performed?

    @current_auth_mode = :jwt
    true
  end

  def authenticate_with_api_key!
    api_key = resolve_valid_api_key
    return render_invalid_api_key! if api_key.nil?

    use_api_key!(api_key)
    true
  end

  def authenticate_with_jwt_or_api_key!
    token = bearer_token
    return authenticate_with_jwt! if token.blank?

    if token.start_with?("df_sk_live_")
      api_key = resolve_valid_api_key
      return render_invalid_api_key! if api_key.nil?

      use_api_key!(api_key)
      return true
    end

    if jwt_like_token?(token)
      return authenticate_with_jwt!
    end

    api_key = resolve_valid_api_key
    if api_key
      use_api_key!(api_key)
      true
    else
      authenticate_with_jwt!
    end
  end

  def resolve_valid_api_key
    token = bearer_token
    return nil if token.blank?

    api_key = ApiKey.authenticate(token)
    return nil if api_key.nil? || api_key.expired?

    api_key
  end

  def use_api_key!(api_key)
    @current_api_key = api_key
    @current_api_user = api_key.user
    @current_auth_mode = :api_key
    api_key.update_columns(last_used_at: Time.current)
  end

  def render_invalid_api_key!
    render json: { error: "Invalid or expired API key" }, status: :unauthorized
    false
  end

  def bearer_token
    request.headers["Authorization"]&.split(" ")&.last
  end

  def jwt_like_token?(token)
    token.count(".") == 2
  end

  def current_api_key
    @current_api_key
  end

  def current_auth_mode
    @current_auth_mode
  end

  def current_user
    return @current_api_user if @current_api_user

    super
  end
end
