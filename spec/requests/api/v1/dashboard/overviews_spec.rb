# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Dashboard::Overviews', type: :request do
  let(:user) { create(:user) }
  let(:restaurant) { create(:restaurant) }
  let!(:restaurant_user) { create(:restaurant_user, user: user, restaurant: restaurant, role: :admin) }

  describe 'GET /api/v1/dashboard/overview' do
    let(:auth_headers) { Devise::JWT::TestHelpers.auth_headers({}, user) }

    context 'when authenticated' do
      it 'returns a successful response' do
        get '/api/v1/dashboard/overview', headers: auth_headers
        expect(response).to have_http_status(:success)
      end

      it 'returns the correct metrics structure' do
        get '/api/v1/dashboard/overview', headers: auth_headers
        json = JSON.parse(response.body)

        expect(json['data']).to include('metrics', 'recent_restaurants')
        expect(json['data']['metrics']).to include(
          'total_restaurants',
          'weekly_bookings',
          'active_vouchers',
          'unread_alerts'
        )
      end

      it 'returns the list of recent restaurants' do
        get '/api/v1/dashboard/overview', headers: auth_headers
        json = JSON.parse(response.body)

        expect(json['data']['recent_restaurants']).to be_an(Array)
        expect(json['data']['recent_restaurants'].first).to include(
          'public_id',
          'name',
          'role',
          'total_customers',
          'total_vouchers',
          'today_reservations'
        )
      end
    end

    context 'when unauthenticated' do
      it 'returns unauthorized' do
        get '/api/v1/dashboard/overview'
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end
end
