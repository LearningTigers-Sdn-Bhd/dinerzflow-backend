# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Restaurants::CustomerLogs', type: :request do
  let(:super_admin) { create(:user, role: :super_admin) }
  let(:restaurant)  { create(:restaurant) }
  let(:restaurant_id) { restaurant.public_id }
  let!(:customer) { create(:customer, restaurant: restaurant) }

  def auth_header(user)
    token, _payload = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil)
    { 'Authorization' => "Bearer #{token}" }
  end

  def owner_user
    user = create(:user, role: :organizer)
    create(:restaurant_user, restaurant: restaurant, user: user, role: :owner)
    user
  end

  def admin_user
    user = create(:user, role: :organizer)
    create(:restaurant_user, restaurant: restaurant, user: user, role: :admin)
    user
  end

  def member_user
    user = create(:user, role: :organizer)
    create(:restaurant_user, restaurant: restaurant, user: user, role: :member)
    user
  end

  # ─── INDEX ────────────────────────────────────────────────────────────────

  describe 'GET /api/v1/restaurants/:restaurant_id/customers/:customer_id/customer_logs' do
    let!(:logs) { create_list(:customer_log, 3, customer: customer) }

    context 'as super_admin' do
      it 'returns logs for the customer' do
        get "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_logs",
            headers: auth_header(super_admin)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['data'].length).to eq(4)
      end
    end

    context 'as restaurant owner' do
      it 'returns logs' do
        get "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_logs",
            headers: auth_header(owner_user)

        expect(response).to have_http_status(:ok)
      end
    end

    context 'as restaurant admin' do
      it 'returns logs' do
        get "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_logs",
            headers: auth_header(admin_user)

        expect(response).to have_http_status(:ok)
      end
    end

    context 'as restaurant member' do
      it 'returns 403' do
        get "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_logs",
            headers: auth_header(member_user)

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'without authentication' do
      it 'returns 401' do
        get "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_logs"
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  # ─── CREATE ───────────────────────────────────────────────────────────────

  describe 'POST /api/v1/restaurants/:restaurant_id/customers/:customer_id/customer_logs' do
    let(:valid_params) do
      { customer_log: { action_name: 'visited', action_description: 'Walked in for dinner' } }
    end

    context 'as any authenticated user (webhook)' do
      it 'creates a log entry' do
        expect {
          post "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_logs",
               params: valid_params,
               headers: auth_header(super_admin)
        }.to change(CustomerLog, :count).by(1)

        expect(response).to have_http_status(:created)
        json = JSON.parse(response.body)
        expect(json['data']['action_name']).to eq('visited')
      end

      it 'also works for a member user' do
        post "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_logs",
             params: valid_params,
             headers: auth_header(member_user)

        expect(response).to have_http_status(:created)
      end
    end

    context 'with missing action_name' do
      it 'returns 422' do
        post "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_logs",
             params: { customer_log: { action_description: 'no name' } },
             headers: auth_header(super_admin)

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context 'without authentication' do
      it 'returns 401' do
        post "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_logs",
             params: valid_params

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end
end
