# frozen_string_literal: true

require 'spec_helper'
ENV['RAILS_ENV'] ||= 'test'
ENV['SECRET_KEY_BASE'] ||= 'test_secret_key_base_at_least_32_bytes_long_1234567890'
require_relative '../config/environment'
abort("The Rails environment is running in production mode!") if Rails.env.production?
require 'rspec/rails'
require 'rspec/openapi'
require 'devise/jwt/test_helpers'
require 'webmock/rspec'

WebMock.disable_net_connect!(allow_localhost: true)

RSpec::OpenAPI.path = 'doc/openapi.yaml'
RSpec::OpenAPI.ignored_path_params = %i[controller action format warden_strategies]
RSpec::OpenAPI.ignored_paths = [
  %r{^/unauthenticated$},
  %r{^/up$},
  %r{^/api/v2/api-docs},
  %r{^/api/v2/docs/schema$}
]
RSpec::OpenAPI.info = {
  title: 'DinerzFlow API v2',
  description: 'DinerzFlow API v2 provides endpoints for restaurant management, reservations, and customer engagement. This documentation is automatically generated from our test suite.',
  version: '2.0.0',
  contact: { name: 'DinerzFlow Support', email: 'info@dinerzflow.com', url: 'https://dinerzflow.com' },
  license: { name: 'Proprietary', url: 'https://dinerzflow.com/disclosure/terms-of-service' }
}
RSpec::OpenAPI.servers = [
  { url: 'http://localhost:3000', description: 'Local development server' },
  { url: 'https://api.dinerzflow.com', description: 'Production server' }
]

RSpec::OpenAPI.tags_builder = ->(example) {
  return example.metadata[:openapi][:tags] if example.metadata[:openapi]&.dig(:tags)
  group = example.metadata[:example_group]
  controller_name = nil
  while group
    if group[:description]&.start_with?("Api::V2::")
      controller_name = group[:description]
      break
    end
    group = group[:parent_example_group]
  end
  if controller_name
    parts = controller_name.sub(/^Api::V2::/, "").split("::")
    [ parts.first ]
  else
    [ "Default" ]
  end
}

RSpec::OpenAPI.post_process_hook = ->(path, records, spec) {
  spec_paths = spec[:paths] || spec["paths"] || {}
  spec_paths.each do |p, methods|
    methods.each do |verb, details|
      next if verb.to_s == "parameters"
      summary = details["summary"] || details[:summary]
      if summary.present? && summary =~ /\[ACCESS_LEVEL:(.+?)\]/
        access_level = $1
        details["x-access-level"] = access_level
        details["summary"] = summary.gsub(/ ?\[ACCESS_LEVEL:.+?\]/, "").strip
      end

      # Limit example size to prevent file bloat
      details["responses"]&.each do |_, res|
        if res.dig("content", "application/json", "example")
          example = res["content"]["application/json"]["example"]
          if example.is_a?(Array) && example.size > 2
            res["content"]["application/json"]["example"] = example.first(2)
          elsif example.is_a?(Hash) && example["data"].is_a?(Array) && example["data"].size > 2
            example["data"] = example["data"].first(2)
          end
        end
      end
    end
  end
}

begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end

RSpec.configure do |config|
  config.include FactoryBot::Syntax::Methods
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!

  # Tunnel x-access-level through summary metadata
  config.before(:each, type: :request) do |example|
    if example.metadata[:openapi]
      access_level = example.metadata[:openapi][:"x-access-level"] || example.metadata[:openapi]["x-access-level"]
      if access_level.present?
        summary = example.metadata[:openapi][:summary] || example.description
        example.metadata[:openapi][:summary] = "#{summary} [ACCESS_LEVEL:#{access_level}]"
      end
    end
  end
end

Shoulda::Matchers.configure do |config|
  config.integrate do |with|
    with.test_framework :rspec
    with.library :rails
  end
end
