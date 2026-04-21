# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Restaurants::Customers', type: :request do
  let(:super_admin) { create(:user, role: :super_admin) }
  let(:restaurant) { create(:restaurant) }
  let(:restaurant_id) { restaurant.public_id }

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

  describe 'GET /api/v1/restaurants/:restaurant_id/customers' do
    let!(:customers) { create_list(:customer, 3, restaurant: restaurant) }
    let!(:archived)  { create(:customer, :archived, restaurant: restaurant) }

    context 'as super_admin' do
      it 'returns active customers' do
        get "/api/v1/restaurants/#{restaurant_id}/customers",
            headers: auth_header(super_admin)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to be true
        expect(json['data'].length).to eq(3)
        expect(json['data'].first).to have_key('current_loyalty_points')
      end

      it 'returns archived customers with status=archived' do
        get "/api/v1/restaurants/#{restaurant_id}/customers",
            params: { status: 'archived' },
            headers: auth_header(super_admin)

        json = JSON.parse(response.body)
        expect(json['data'].length).to eq(1)
      end

      it 'returns all customers with status=all' do
        get "/api/v1/restaurants/#{restaurant_id}/customers",
            params: { status: 'all' },
            headers: auth_header(super_admin)

        json = JSON.parse(response.body)
        expect(json['data'].length).to eq(4)
      end

      it 'returns active customers for formOnly sorted alphabetically with limited fields' do
        create(:customer, restaurant: restaurant, name: 'Zara')
        create(:customer, restaurant: restaurant, name: 'Aaron')

        get "/api/v1/restaurants/#{restaurant_id}/customers",
            params: { formOnly: true },
            headers: auth_header(super_admin)

        expect(response).to have_http_status(:ok)

        json = JSON.parse(response.body)
        names = json['data'].map { |item| item['name'] }
        expect(names).to eq(names.sort)
        expect(names).not_to include(archived.name)

        json['data'].each do |item|
          expect(item.keys).to match_array(%w[public_id name phone email])
        end
      end
    end

    context 'as restaurant member' do
      it 'returns customers for their restaurant' do
        get "/api/v1/restaurants/#{restaurant_id}/customers",
            headers: auth_header(member_user)

        expect(response).to have_http_status(:ok)
      end
    end

    context 'without authentication' do
      it 'returns 401' do
        get "/api/v1/restaurants/#{restaurant_id}/customers"
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  # ─── SHOW ─────────────────────────────────────────────────────────────────

  describe 'GET /api/v1/restaurants/:restaurant_id/customers/:id' do
    let!(:customer) { create(:customer, restaurant: restaurant) }

    context 'as super_admin' do
      it 'returns the customer with labels' do
        get "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}",
            headers: auth_header(super_admin)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['data']['public_id']).to eq(customer.public_id)
        expect(json['data']).to have_key('labels')
        expect(json['data']['current_loyalty_points']).to eq(customer.customer_loyalty_point.current_points)
      end
    end

    context 'with invalid id' do
      it 'returns 404' do
        get "/api/v1/restaurants/#{restaurant_id}/customers/nonexistent",
            headers: auth_header(super_admin)

        expect(response).to have_http_status(:not_found)
      end
    end
  end

  # ─── CUSTOMER REVIEWS ──────────────────────────────────────────────────────

  describe 'GET /api/v1/restaurants/:restaurant_id/customers/:customer_id/customer_reviews' do
    let!(:customer) { create(:customer, restaurant: restaurant) }
    let!(:old_review) do
      create(:customer_review, customer: customer, message: 'Old review', completed_at: 2.days.ago)
    end
    let!(:latest_review) do
      create(:customer_review, customer: customer, message: 'Latest review', completed_at: 1.day.ago)
    end

    context 'as super_admin' do
      it 'returns reviews ordered by latest completed_at first' do
        get "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_reviews",
            headers: auth_header(super_admin)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to be true
        expect(json['data'].map { |item| item['id'] }).to eq([ latest_review.id, old_review.id ])
      end
    end

    context 'as restaurant member' do
      it 'returns customer reviews' do
        get "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_reviews",
            headers: auth_header(member_user)

        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe 'GET /api/v1/restaurants/:restaurant_id/customers/:customer_id/customer_reviews/:id' do
    let!(:customer) { create(:customer, restaurant: restaurant) }
    let!(:customer_review) { create(:customer_review, customer: customer) }

    context 'as super_admin' do
      it 'returns a single customer review' do
        get "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_reviews/#{customer_review.id}",
            headers: auth_header(super_admin)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to be true
        expect(json['data']['id']).to eq(customer_review.id)
      end
    end

    it 'returns 404 for review not under customer' do
      another_customer = create(:customer, restaurant: restaurant)
      another_review = create(:customer_review, customer: another_customer)

      get "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_reviews/#{another_review.id}",
          headers: auth_header(super_admin)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'GET /api/v1/restaurants/:restaurant_id/customers/:customer_id/customer_loyalty_points' do
    let!(:customer) { create(:customer, restaurant: restaurant) }

    context 'as super_admin' do
      it 'returns loyalty summary and transactions ordered newest first' do
        customer.customer_loyalty_point.update!(
          current_points: 440,
          lifetime_earned_points: 600,
          lifetime_redeemed_points: 120,
          lifetime_expired_points: 40
        )

        older_transaction = create(
          :customer_loyalty_point_transaction,
          customer: customer,
          transaction_type: 'earned',
          points: 50,
          note: 'Reservation created',
          metadata: { event: 'reservation_created' },
          created_at: 1.hour.from_now
        )
        newer_transaction = create(
          :customer_loyalty_point_transaction,
          customer: customer,
          transaction_type: 'redeemed',
          points: 100,
          note: 'Voucher redeemed',
          metadata: { event: 'voucher_redeemed' },
          created_at: 2.hours.from_now
        )

        get "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_loyalty_points",
            headers: auth_header(super_admin)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)

        expect(json['success']).to be true
        expect(json['data']['summary']).to eq(
          {
            'current_points' => 440,
            'lifetime_earned_points' => 600,
            'lifetime_redeemed_points' => 120,
            'lifetime_expired_points' => 40
          }
        )
        expect(json['data']['transactions'].first(2).map { |transaction| transaction['id'] }).to eq(
          [ newer_transaction.id, older_transaction.id ]
        )
        expect(json['data']['transactions'].first).to include(
          'reference_id' => newer_transaction.reference_id,
          'transaction_type' => 'redeemed',
          'points' => 100,
          'note' => 'Voucher redeemed',
          'metadata' => include('event' => 'voucher_redeemed')
        )
      end

      it 'returns zero summary and empty transactions when no loyalty rows exist' do
        customer.customer_loyalty_point_transactions.delete_all
        customer.customer_loyalty_point&.delete

        get "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_loyalty_points",
            headers: auth_header(super_admin)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)

        expect(json['data']['summary']).to eq(
          {
            'current_points' => 0,
            'lifetime_earned_points' => 0,
            'lifetime_redeemed_points' => 0,
            'lifetime_expired_points' => 0
          }
        )
        expect(json['data']['transactions']).to eq([])
      end
    end

    context 'as restaurant member' do
      it 'returns customer loyalty points' do
        get "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/customer_loyalty_points",
            headers: auth_header(member_user)

        expect(response).to have_http_status(:ok)
      end
    end

    context 'with invalid customer id' do
      it 'returns 404' do
        get "/api/v1/restaurants/#{restaurant_id}/customers/nonexistent/customer_loyalty_points",
            headers: auth_header(super_admin)

        expect(response).to have_http_status(:not_found)
      end
    end
  end

  # ─── CREATE ───────────────────────────────────────────────────────────────

  describe 'POST /api/v1/restaurants/:restaurant_id/customers' do
    let(:valid_params) do
      { customer: { name: 'John Doe', email: 'new@example.com', phone: '0123456789', gender: 'male', age: 25 } }
    end

    context 'as super_admin' do
      it 'creates a customer' do
        expect {
          post "/api/v1/restaurants/#{restaurant_id}/customers",
               params: valid_params,
               headers: auth_header(super_admin)
        }.to change(Customer, :count).by(1)

        expect(response).to have_http_status(:created)
        json = JSON.parse(response.body)
        expect(json['data']['email']).to eq('new@example.com')
      end

      it 'creates a customer with labels' do
        custom_label = create(:custom_label, restaurant: restaurant)

        post "/api/v1/restaurants/#{restaurant_id}/customers",
             params: {
               customer: {
                 name: 'John Doe',
                 email: 'labeled@example.com',
                 customer_labels_attributes: [ { custom_label_id: custom_label.id, value: 'Pizza' } ]
               }
             },
             headers: auth_header(super_admin)

        expect(response).to have_http_status(:created)
        json = JSON.parse(response.body)
        expect(json['data']['labels'].first['value']).to eq('Pizza')
      end

      it 'returns 422 on duplicate email within same restaurant' do
        create(:customer, restaurant: restaurant, email: 'dup@example.com')

        post "/api/v1/restaurants/#{restaurant_id}/customers",
             params: { customer: { name: 'John Doe', email: 'dup@example.com' } },
             headers: auth_header(super_admin)

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context 'as restaurant member' do
      it 'creates a customer' do
        post "/api/v1/restaurants/#{restaurant_id}/customers",
             params: valid_params,
             headers: auth_header(member_user)

        expect(response).to have_http_status(:created)
      end
    end
  end

  # ─── UPDATE ───────────────────────────────────────────────────────────────

  describe 'PATCH /api/v1/restaurants/:restaurant_id/customers/:id' do
    let!(:customer) { create(:customer, restaurant: restaurant) }

    context 'as super_admin' do
      it 'updates the customer' do
        patch "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}",
              params: { customer: { age: 30 } },
              headers: auth_header(super_admin)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['data']['age']).to eq(30)
      end
    end

    context 'as member' do
      it 'can update' do
        patch "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}",
              params: { customer: { phone: '0198765432' } },
              headers: auth_header(member_user)

        expect(response).to have_http_status(:ok)
      end
    end
  end

  # ─── DESTROY (archive) ────────────────────────────────────────────────────

  describe 'DELETE /api/v1/restaurants/:restaurant_id/customers/:id' do
    let!(:customer) { create(:customer, restaurant: restaurant) }

    context 'as owner' do
      it 'archives the customer' do
        delete "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}",
               headers: auth_header(owner_user)

        expect(response).to have_http_status(:ok)
        expect(customer.reload.deleted_at).not_to be_nil
      end
    end

    context 'as member' do
      it 'returns 403' do
        delete "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}",
               headers: auth_header(member_user)

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  # ─── RESTORE ──────────────────────────────────────────────────────────────

  describe 'PATCH /api/v1/restaurants/:restaurant_id/customers/:id/restore' do
    let!(:customer) { create(:customer, :archived, restaurant: restaurant) }

    context 'as restaurant admin' do
      it 'restores the customer' do
        patch "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/restore",
              headers: auth_header(admin_user)

        expect(response).to have_http_status(:ok)
        expect(customer.reload.deleted_at).to be_nil
      end
    end

    context 'as member' do
      it 'returns 403' do
        patch "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/restore",
              headers: auth_header(member_user)

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  # ─── FORCE DELETE ─────────────────────────────────────────────────────────

  describe 'DELETE /api/v1/restaurants/:restaurant_id/customers/:id/force_delete' do
    let!(:customer) { create(:customer, restaurant: restaurant) }

    context 'as super_admin' do
      it 'permanently deletes the customer' do
        expect {
          delete "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/force_delete",
                 headers: auth_header(super_admin)
        }.to change(Customer, :count).by(-1)

        expect(response).to have_http_status(:ok)
      end
    end

    context 'as restaurant owner' do
      it 'permanently deletes the customer' do
        expect {
          delete "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/force_delete",
                 headers: auth_header(owner_user)
        }.to change(Customer, :count).by(-1)
      end
    end

    context 'as restaurant admin' do
      it 'returns 403' do
        delete "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/force_delete",
               headers: auth_header(admin_user)

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  # ─── BULK ACTIONS ─────────────────────────────────────────────────────────

  describe 'POST /api/v1/restaurants/:restaurant_id/customers/bulk_archive' do
    let!(:customers) { create_list(:customer, 3, restaurant: restaurant) }
    let(:ids) { customers.map(&:public_id) }

    context 'as owner' do
      it 'archives the selected customers' do
        post "/api/v1/restaurants/#{restaurant_id}/customers/bulk_archive",
             params: { ids: ids },
             headers: auth_header(owner_user)

        expect(response).to have_http_status(:ok)
        expect(customers.first.reload.deleted_at).not_to be_nil
        expect(customers.last.reload.deleted_at).not_to be_nil
      end

      it 'returns error if ids param is missing' do
        post "/api/v1/restaurants/#{restaurant_id}/customers/bulk_archive",
             params: {},
             headers: auth_header(owner_user)

        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end

  describe 'POST /api/v1/restaurants/:restaurant_id/customers/bulk_restore' do
    let!(:customers) { create_list(:customer, 3, :archived, restaurant: restaurant) }
    let(:ids) { customers.map(&:public_id) }

    context 'as owner' do
      it 'restores the selected customers' do
        post "/api/v1/restaurants/#{restaurant_id}/customers/bulk_restore",
             params: { ids: ids },
             headers: auth_header(owner_user)

        expect(response).to have_http_status(:ok)
        expect(customers.first.reload.deleted_at).to be_nil
        expect(customers.last.reload.deleted_at).to be_nil
      end
    end
  end

  describe 'DELETE /api/v1/restaurants/:restaurant_id/customers/bulk_force_delete' do
    let!(:customers) { create_list(:customer, 3, restaurant: restaurant) }
    let(:ids) { customers.map(&:public_id) }

    context 'as owner' do
      it 'permanently deletes the selected customers' do
        expect {
          delete "/api/v1/restaurants/#{restaurant_id}/customers/bulk_force_delete",
                 params: { ids: ids },
                 headers: auth_header(owner_user)
        }.to change(Customer, :count).by(-3)

        expect(response).to have_http_status(:ok)
      end
    end

    context 'as member' do
      it 'returns 403' do
        delete "/api/v1/restaurants/#{restaurant_id}/customers/bulk_force_delete",
               params: { ids: ids },
               headers: auth_header(member_user)

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  # ─── ASSIGN LABEL ─────────────────────────────────────────────────────────

  describe 'POST /api/v1/restaurants/:restaurant_id/customers/:id/assign_label' do
    let!(:customer)     { create(:customer, restaurant: restaurant) }
    let!(:custom_label) { create(:custom_label, restaurant: restaurant) }

    context 'as super_admin' do
      it 'assigns a label value to a customer' do
        post "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/assign_label",
             params: { custom_label_id: custom_label.id, value: 'Roti Canai' },
             headers: auth_header(super_admin)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['data']['value']).to eq('Roti Canai')
      end

      it 'updates an existing label value' do
        create(:customer_label, customer: customer, custom_label: custom_label, value: 'Old')

        post "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/assign_label",
             params: { custom_label_id: custom_label.id, value: 'New' },
             headers: auth_header(super_admin)

        expect(response).to have_http_status(:ok)
        expect(customer.customer_labels.find_by(custom_label: custom_label).value).to eq('New')
      end

      it 'returns 404 for unknown custom_label_id' do
        post "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/assign_label",
             params: { custom_label_id: 99999, value: 'x' },
             headers: auth_header(super_admin)

        expect(response).to have_http_status(:not_found)
      end
    end
  end

  # ─── REMOVE LABEL ─────────────────────────────────────────────────────────

  describe 'DELETE /api/v1/restaurants/:restaurant_id/customers/:id/remove_label' do
    let!(:customer)        { create(:customer, restaurant: restaurant) }
    let!(:custom_label)    { create(:custom_label, restaurant: restaurant) }
    let!(:customer_label)  { create(:customer_label, customer: customer, custom_label: custom_label) }

    context 'as super_admin' do
      it 'removes the label from the customer' do
        expect {
          delete "/api/v1/restaurants/#{restaurant_id}/customers/#{customer.public_id}/remove_label",
                 params: { custom_label_id: custom_label.id },
                 headers: auth_header(super_admin)
        }.to change(CustomerLabel, :count).by(-1)

        expect(response).to have_http_status(:ok)
      end
    end
  end
end
