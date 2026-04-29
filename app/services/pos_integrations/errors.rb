# frozen_string_literal: true

module PosIntegrations
  module Errors
    class UnsupportedBrandError < StandardError; end
    class MissingConfigError < StandardError; end
    class SignatureVerificationError < StandardError; end
  end
end
