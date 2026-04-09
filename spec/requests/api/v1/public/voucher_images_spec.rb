# frozen_string_literal: true

require 'swagger_helper'

RSpec.describe 'Api::V1::Public::VoucherImages', type: :request do
  let(:restaurant) { create(:restaurant) }
  let(:voucher) { create(:voucher, restaurant: restaurant) }
  let(:customer) { create(:customer) }
  let(:customer_voucher) { create(:customer_voucher, customer: customer, voucher: voucher) }

  path '/api/v1/generate-image/{id}' do
    parameter name: :id, in: :path, type: :string, description: 'CustomerVoucher public_id'

    get 'Retrieves data for voucher image generation' do
      tags 'Public'
      produces 'application/json'

      response '200', 'data retrieved' do
        let(:id) { customer_voucher.public_id }

        after do |example|
          example.metadata[:response][:content] = {
            'application/json' => {
              example: JSON.parse(response.body, symbolize_names: true)
            }
          }
        end

        run_test! do |response|
          data = JSON.parse(response.body)
          expect(data['public_id']).to eq(customer_voucher.public_id)
          expect(data['code']).to eq(customer_voucher.code)
          expect(data['customer_name']).to eq(customer.name)
          expect(data['voucher_name']).to eq(voucher.name)
          expect(data['updated_at']).to be_a(Integer)
          expect(data['voucher_updated_at']).to be_a(Integer)
        end
      end

      response '404', 'customer voucher not found' do
        let(:id) { 'invalid' }
        run_test!
      end
    end
  end

  path '/api/v1/generate-preview/{id}' do
    parameter name: :id, in: :path, type: :string, description: 'Voucher public_id'

    get 'Retrieves preview data for voucher image generation' do
      tags 'Public'
      produces 'application/json'

      response '200', 'preview data retrieved' do
        let(:id) { voucher.public_id }

        after do |example|
          example.metadata[:response][:content] = {
            'application/json' => {
              example: JSON.parse(response.body, symbolize_names: true)
            }
          }
        end

        run_test! do |response|
          data = JSON.parse(response.body)
          expect(data['public_id']).to eq(voucher.public_id)
          expect(data['voucher_name']).to eq(voucher.name)
          expect(data['voucher_updated_at']).to be_a(Integer)
        end
      end

      response '404', 'voucher not found' do
        let(:id) { 'invalid' }
        run_test!
      end
    end
  end
end
