# frozen_string_literal: true

module Pos
  # A refusal the cashier can act on. The API returns the message with a 422.
  class Error < StandardError; end
end
