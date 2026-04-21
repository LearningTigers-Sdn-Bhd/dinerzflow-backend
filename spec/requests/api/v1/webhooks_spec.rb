# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Api::V1::Webhooks", type: :request do
  let(:user) { create(:user) }
  let(:api_key) { create(:api_key, user: user) }
  let(:restaurant) { create(:restaurant) }
  let!(:restaurant_user) { create(:restaurant_user, restaurant: restaurant, user: user, role: :owner) }

  let(:restaurant_public_id) { restaurant.public_id }
  let(:phone) { '1234567890' }
  let(:headers) { { "Authorization" => "Bearer #{api_key.raw_token}" } }

  describe "Onboarding Webhooks" do
    describe "POST /api/v1/webhooks/onboarding/validate_customer" do
      it "returns exists true and success info if customer exists" do
        customer = create(
          :customer,
          restaurant: restaurant,
          phone: phone,
          name: "John Doe"
        )
        create(:customer_review, customer: customer)
        post "/api/v1/webhooks/onboarding/validate_customer",
             params: { restaurant_public_id: restaurant_public_id, phone: phone },
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['exists']).to eq(true)
        expect(json['name']).to eq("John Doe")
        expect(json['customer_public_id']).to eq(customer.public_id)
        expect(json['is_completed_review']).to eq(true)
        expect(json['success']).to eq(true)
        expect(json['message']).to eq("Customer found.")
      end

      it "returns exists false if customer does not exist" do
        post "/api/v1/webhooks/onboarding/validate_customer",
             params: { restaurant_public_id: restaurant_public_id, phone: '9999999999' },
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['exists']).to eq(false)
        expect(json['name']).to be_nil
        expect(json['customer_public_id']).to be_nil
        expect(json['is_completed_review']).to eq(false)
        expect(json['success']).to eq(true)
        expect(json['message']).to eq("Customer not found.")
      end
    end

    describe "POST /api/v1/webhooks/onboarding/register" do
      let!(:favorite_dish_label) { create(:custom_label, restaurant: restaurant, label: 'Favorite Dish') }
      let!(:birthday_month_label) { create(:custom_label, restaurant: restaurant, label: 'Birthday Month') }

      it "registers a new customer with age, gender, and birth date" do
        new_phone = '5555551234'
        expect {
          post "/api/v1/webhooks/onboarding/register",
               params: {
                 restaurant_public_id: restaurant_public_id,
                 phone: new_phone,
                 name: 'Profile User',
                 age: 30,
                 gender: 'MALE',
                 birth_date: '1995-05-10'
               },
               headers: headers
        }.to change(CustomerLoyaltyPointTransaction, :count).by(1)
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to eq(true)
        expect(json['customer']['phone']).to eq(new_phone)
        expect(json['customer']['age']).to eq(30)
        expect(json['customer']['gender']).to eq('male') # Should be lowercased
        expect(json['customer']['birth_date']).to eq('1995-05-10')
        expect(json['customer']['is_completed_review']).to eq(false)
        expect(Customer.find_by(phone: new_phone).customer_loyalty_point.current_points).to eq(5)
      end

      it "registers a new customer" do
        new_phone = '5555555555'
        expect {
          post "/api/v1/webhooks/onboarding/register",
               params: { restaurant_public_id: restaurant_public_id, phone: new_phone, name: 'New User' },
               headers: headers
        }.to change(CustomerLoyaltyPointTransaction, :count).by(1)
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to eq(true)
        expect(json['customer']['phone']).to eq(new_phone)
        expect(json['customer']['name']).to eq('New User')
        expect(json['customer']['is_completed_review']).to eq(false)
        expect(Customer.find_by(phone: new_phone).customer_loyalty_point.current_points).to eq(5)
      end

      it "returns existing customer if already exists" do
        create(:customer, restaurant: restaurant, phone: phone, name: 'Existing User')
        expect {
          post "/api/v1/webhooks/onboarding/register",
               params: { restaurant_public_id: restaurant_public_id, phone: phone },
               headers: headers
        }.not_to change(CustomerLoyaltyPointTransaction, :count)
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to eq(true)
        expect(json['customer']['phone']).to eq(phone)
        expect(json['customer']['name']).to eq('Existing User')
        expect(json['customer']['is_completed_review']).to eq(false)
      end

      it "creates labels from payload values" do
        post "/api/v1/webhooks/onboarding/register",
             params: {
               restaurant_public_id: restaurant_public_id,
               phone: '5551000001',
               labels: {
                  favorite_dish_label.payload => 'Pizza',
                  birthday_month_label.payload => 'April'
                }
              },
              headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        customer = restaurant.customers.find_by(phone: '5551000001')

        expect(customer.customer_labels.count).to eq(2)
        expect(customer.customer_labels.find_by(custom_label: favorite_dish_label)&.value).to eq('Pizza')
        expect(json['customer']['labels']).to include(include('payload' => favorite_dish_label.payload, 'value' => 'Pizza'))
        expect(json['customer']['labels']).to include(include('payload' => birthday_month_label.payload, 'value' => 'April'))
      end

      it "updates existing labels and leaves unspecified labels unchanged" do
        customer = create(:customer, restaurant: restaurant, phone: '5551000002')
        create(:customer_label, customer: customer, custom_label: favorite_dish_label, value: 'Pasta')
        create(:customer_label, customer: customer, custom_label: birthday_month_label, value: 'March')

        post "/api/v1/webhooks/onboarding/register",
             params: {
               restaurant_public_id: restaurant_public_id,
               phone: '5551000002',
               labels: {
                  favorite_dish_label.payload => 'Pizza'
                }
              },
              headers: headers

        expect(response).to have_http_status(:ok)
        expect(customer.reload.customer_labels.find_by(custom_label: favorite_dish_label)&.value).to eq('Pizza')
        expect(customer.customer_labels.find_by(custom_label: birthday_month_label)&.value).to eq('March')
      end

      it "clears labels on null values and omits them from the response" do
        customer = create(:customer, restaurant: restaurant, phone: '5551000003')
        create(:customer_label, customer: customer, custom_label: favorite_dish_label, value: 'Pasta')

        post "/api/v1/webhooks/onboarding/register",
             params: {
               restaurant_public_id: restaurant_public_id,
               phone: '5551000003',
               labels: {
                  favorite_dish_label.payload => nil
                }
              },
              headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(customer.reload.customer_labels.find_by(custom_label: favorite_dish_label)).to be_nil
        expect(json['customer']['labels']).not_to include(include('payload' => favorite_dish_label.payload))
      end

      it "clears labels on empty string values and preserves whitespace-only strings" do
        customer = create(:customer, restaurant: restaurant, phone: '5551000004')
        create(:customer_label, customer: customer, custom_label: favorite_dish_label, value: 'Pasta')

        post "/api/v1/webhooks/onboarding/register",
             params: {
               restaurant_public_id: restaurant_public_id,
               phone: '5551000004',
               labels: {
                  favorite_dish_label.payload => '',
                  birthday_month_label.payload => '   '
                }
              },
              headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        customer.reload

        expect(customer.customer_labels.find_by(custom_label: favorite_dish_label)).to be_nil
        expect(customer.customer_labels.find_by(custom_label: birthday_month_label)&.value).to eq('   ')
        expect(json['customer']['labels']).not_to include(include('payload' => favorite_dish_label.payload))
        expect(json['customer']['labels']).to include(include('payload' => birthday_month_label.payload, 'value' => '   '))
      end

      it "ignores unknown payload keys" do
        post "/api/v1/webhooks/onboarding/register",
             params: {
               restaurant_public_id: restaurant_public_id,
               phone: '5551000005',
               labels: {
                  unknown_label: 'Ignored',
                  favorite_dish_label.payload => 'Pizza'
                }
              },
              headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['customer']['labels']).to contain_exactly(include('payload' => favorite_dish_label.payload, 'value' => 'Pizza'))
      end
    end

    describe "POST /api/v1/webhooks/onboarding/customer_review" do
      it "marks customer review as completed" do
        customer = create(:customer, restaurant: restaurant)
        initial_points = Customers::LoyaltyPointsService::ACCOUNT_CREATED_POINTS
        review_points = Customers::LoyaltyPointsService::REVIEW_SUBMITTED_POINTS
        first_review_points = Customers::LoyaltyPointsService::FIRST_REVIEW_BONUS_POINTS

        expected_change = 0
        expected_change += 1 if review_points > 0
        expected_change += 1 if first_review_points > 0

        expect {
          post "/api/v1/webhooks/onboarding/customer_review",
               params: {
                  restaurant_public_id: restaurant_public_id,
                  customer_public_id: customer.public_id
                },
                headers: headers
        }.to change(CustomerLoyaltyPointTransaction, :count).by(expected_change)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to eq(true)
        expect(json['message']).to eq('Customer review saved.')
        expect(json['customer']['public_id']).to eq(customer.public_id)
        expect(json['customer']['is_completed_review']).to eq(true)
        expect(json['customer']['customer_review']).to be_present
        expect(customer.reload.customer_review).to be_present
        expect(customer.customer_loyalty_point.current_points).to eq(initial_points + review_points + first_review_points)
      end

      it "saves star rating when provided" do
        customer = create(:customer, restaurant: restaurant)

        post "/api/v1/webhooks/onboarding/customer_review",
             params: {
               restaurant_public_id: restaurant_public_id,
               customer_public_id: customer.public_id,
               star: 4,
               message: "Good overall"
             },
             headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to eq(true)
        expect(json['customer']['customer_review']['star']).to eq(4)
        expect(customer.reload.customer_review.star).to eq(4)
      end

      it "creates a new review entry on each submission" do
        customer = create(:customer, restaurant: restaurant)
        initial_points = Customers::LoyaltyPointsService::ACCOUNT_CREATED_POINTS
        review_points = Customers::LoyaltyPointsService::REVIEW_SUBMITTED_POINTS
        first_review_points = Customers::LoyaltyPointsService::FIRST_REVIEW_BONUS_POINTS

        expected_change = 0
        expected_change += 1 if review_points > 0 # First review submission
        expected_change += 1 if first_review_points > 0 # Bonus for first review
        expected_change += 1 if review_points > 0 # Second review submission

        expect {
          post "/api/v1/webhooks/onboarding/customer_review",
               params: {
                 restaurant_public_id: restaurant_public_id,
                 customer_public_id: customer.public_id,
                 star: 4,
                 message: "First review"
               },
               headers: headers

          post "/api/v1/webhooks/onboarding/customer_review",
               params: {
                 restaurant_public_id: restaurant_public_id,
                 customer_public_id: customer.public_id,
                 star: 5,
                 message: "Second review"
               },
               headers: headers
        }.to change(CustomerLoyaltyPointTransaction, :count).by(expected_change)

        expect(response).to have_http_status(:ok)
        customer.reload
        expect(customer.customer_reviews.count).to eq(2)
        expect(customer.customer_review.message).to eq("Second review")
        # points: initial + (2 * review_points) + first_review_points
        expect(customer.customer_loyalty_point.current_points).to eq(initial_points + (2 * review_points) + first_review_points)
      end

      it "saves message or proof image fields when provided" do
        customer = create(:customer, restaurant: restaurant)

        post "/api/v1/webhooks/onboarding/customer_review",
             params: {
               restaurant_public_id: restaurant_public_id,
               customer_public_id: customer.public_id,
               message: "Excellent ambiance",
               proof_img_url: "https://example.com/proof.png"
             },
             headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to eq(true)
        expect(json['customer']['is_completed_review']).to eq(true)
        expect(json['customer']['customer_review']['message']).to eq('Excellent ambiance')
        expect(json['customer']['customer_review']['proof_img_url']).to eq('https://example.com/proof.png')

        review = customer.reload.customer_review
        expect(review).to be_present
        expect(review.message).to eq('Excellent ambiance')
        expect(review.proof_img_url).to eq('https://example.com/proof.png')
      end

      it "normalizes empty message and image sentinel values to nil" do
        customer = create(:customer, restaurant: restaurant)

        post "/api/v1/webhooks/onboarding/customer_review",
             params: {
               restaurant_public_id: restaurant_public_id,
               customer_public_id: customer.public_id,
               message: "",
               proof_img_url: "empty"
             },
             headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to eq(true)
        expect(json['customer']['is_completed_review']).to eq(true)
        expect(json['customer']['customer_review']['message']).to be_nil
        expect(json['customer']['customer_review']['proof_img_url']).to be_nil

        review = customer.reload.customer_review
        expect(review).to be_present
        expect(review.message).to be_nil
        expect(review.proof_img_url).to be_nil
      end

      it "returns validation error for invalid star" do
        customer = create(:customer, restaurant: restaurant)

        post "/api/v1/webhooks/onboarding/customer_review",
             params: {
               restaurant_public_id: restaurant_public_id,
               customer_public_id: customer.public_id,
               star: 7
             },
             headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to eq(false)
        expect(json['message']).to eq('star must be an integer between 1 and 5')
        expect(customer.reload.customer_review).to be_nil
      end

      it "returns an error when customer is not found" do
        post "/api/v1/webhooks/onboarding/customer_review",
             params: {
               restaurant_public_id: restaurant_public_id,
               customer_public_id: 'missing_customer_public_id'
             },
             headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to eq(false)
        expect(json['message']).to eq('Customer not found.')
      end
    end
  end

  describe "Voucher Webhooks" do
    let!(:voucher) { create(:voucher, restaurant: restaurant, code: 'TESTVOUCHER') }

    describe "POST /api/v1/webhooks/vouchers/auto_distribute" do
      it "distributes a voucher" do
        post "/api/v1/webhooks/vouchers/auto_distribute",
             params: { restaurant_public_id: restaurant_public_id, phone: phone, voucher_code: voucher.code },
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to be true
        expect(json['customer_vouchers']).to be_an(Array)
        expect(json['customer_vouchers'].first['public_id']).to be_present
      end
    end

    describe "POST /api/v1/webhooks/vouchers/auto_distribute_all" do
      it "distributes all vouchers" do
        post "/api/v1/webhooks/vouchers/auto_distribute_all",
             params: { restaurant_public_id: restaurant_public_id, phone: phone },
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to be true
        expect(json['customer_vouchers']).to be_an(Array)
      end
    end

    describe "POST /api/v1/webhooks/vouchers/bulk_distribute" do
      it "distributes multiple vouchers and returns array of customer_vouchers" do
        post "/api/v1/webhooks/vouchers/bulk_distribute",
             params: {
               restaurant_public_id: restaurant_public_id,
               phone: phone,
               voucher_codes: [ voucher.code ]
             },
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['success']).to be true
        expect(json['customer_vouchers']).to be_an(Array)
        expect(json['customer_vouchers'].first['public_id']).to be_a(String)
      end
    end

    describe "POST /api/v1/webhooks/vouchers/fetch_customer_vouchers" do
      it "fetches customer vouchers" do
        customer = create(:customer, restaurant: restaurant, phone: phone)
        create(:customer_voucher, customer: customer, voucher: voucher)
        post "/api/v1/webhooks/vouchers/fetch_customer_vouchers",
            params: { restaurant_public_id: restaurant_public_id, phone: phone },
            headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['customer_vouchers']).not_to be_empty
        expect(json['customer_vouchers'].first['public_id']).to be_a(String)
      end
    end
  end

  describe "Reservation Webhooks" do
    before do
      # Create necessary features and config for auto reservation
      create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation)
    end

    describe "POST /api/v1/webhooks/reservations/book_init" do
      it "checks if customer exists" do
        create(:customer, restaurant: restaurant, phone: phone)
        post "/api/v1/webhooks/reservations/book_init",
             params: { restaurant_public_id: restaurant_public_id, phone: phone },
             headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['exists']).to eq(true)
        expect(json['success']).to eq(true)
      end
    end

    describe "POST /api/v1/webhooks/reservations/fetch" do
      it "fetches active reservations" do
        post "/api/v1/webhooks/reservations/fetch",
             params: { restaurant_public_id: restaurant_public_id, phone: phone },
             headers: headers
        expect(response).to have_http_status(:ok)
      end
    end
  end
end
