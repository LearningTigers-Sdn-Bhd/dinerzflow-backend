# frozen_string_literal: true

module Api
  module V2
    module Spreadsheet
      class CustomerExportSerializer < Api::V2::BaseSerializer
        attributes :id, :filename, :created_at
      end
    end
  end
end
