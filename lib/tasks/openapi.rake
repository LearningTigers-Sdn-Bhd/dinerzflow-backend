# frozen_string_literal: true

namespace :openapi do
  desc "Generate public and internal OpenAPI variants"
  task variants: :environment do
    Openapi::SchemaVariantGenerator.new.call
  end
end
