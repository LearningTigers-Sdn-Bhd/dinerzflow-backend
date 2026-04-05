# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Vouchers::DistributionService, type: :service do
  let(:restaurant) { create(:restaurant) }
  let!(:voucher) { create(:voucher, restaurant: restaurant, code: 'WELCOME10', active_status: true, count_limit: 10) }
  let(:phone) { '1234567890' }

  subject { described_class.new(restaurant_id: restaurant.id) }

  describe '#distribute_to_customer' do
    it 'creates a new customer and assigns a voucher by code' do
      expect {
        result = subject.distribute_to_customer(phone: phone, voucher_code: voucher.code)
        expect(result[:success]).to be true
        expect(result[:customer_vouchers].first[:public_id]).to be_present
        expect(result[:customer_vouchers].first[:code]).to be_present
      }.to change(Customer, :count).by(1)
       .and change(CustomerVoucher, :count).by(1)
    end

    it 'assigns a voucher by public_id' do
      expect {
        result = subject.distribute_to_customer(phone: phone, voucher_id: voucher.public_id)
        expect(result[:success]).to be true
        expect(result[:customer_vouchers].first[:public_id]).to be_present
        expect(result[:customer_vouchers].first[:code]).to be_present
      }.to change(CustomerVoucher, :count).by(1)
    end

    it 'gracefully handles existing assignments and returns existing public_id' do
      customer = create(:customer, restaurant: restaurant, phone: phone)
      cv = create(:customer_voucher, customer: customer, voucher: voucher)

      expect {
        result = subject.distribute_to_customer(phone: phone, voucher_code: voucher.code)
        expect(result[:success]).to be true
        expect(result[:customer_vouchers].first[:public_id]).to eq(cv.public_id)
        expect(result[:customer_vouchers].first[:code]).to eq(cv.code)
        expect(result[:already_assigned]).to be true
      }.not_to change(CustomerVoucher, :count)
    end

    it 'assigns a voucher by code case-insensitively' do
      result = subject.distribute_to_customer(phone: phone, voucher_code: voucher.code.downcase)
      expect(result[:success]).to be true
      expect(result[:customer_vouchers].first[:public_id]).to be_present
      expect(result[:customer_vouchers].first[:code]).to be_present
    end

    it 'does NOT create a customer if the voucher code is invalid' do
      expect {
        result = subject.distribute_to_customer(phone: '0000000000', voucher_code: 'INVALID')
        expect(result[:success]).to be false
        expect(result[:message]).to include("Voucher not found")
      }.not_to change(Customer, :count)
    end

    it 'creates a new customer with name and email if provided' do
      name = 'John Doe'
      email = 'john@example.com'
      expect {
        subject.distribute_to_customer(phone: phone, voucher_code: voucher.code, name: name, email: email)
      }.to change(Customer, :count).by(1)

      customer = Customer.find_by(phone: phone)
      expect(customer.name).to eq(name)
      expect(customer.email).to eq(email)
    end

    it 'fails if count_limit is reached' do
      voucher.update(count_limit: 1, is_limited: true)
      create(:customer_voucher, voucher: voucher) # limit reached

      result = subject.distribute_to_customer(phone: '9999999999', voucher_code: voucher.code)
      expect(result[:success]).to be false
      expect(result[:message]).to include("reached its distribution limit")
    end
  end

  describe '#bulk_distribute_to_customer' do
    let!(:voucher2) { create(:voucher, restaurant: restaurant, code: 'PROMO20', active_status: true) }

    it 'distributes multiple vouchers by codes and ids to one customer' do
      expect {
        result = subject.bulk_distribute_to_customer(
          phone: phone,
          voucher_codes: [ voucher.code ],
          voucher_ids: [ voucher2.public_id ]
        )
        expect(result[:success]).to be true
        expect(result[:customer_vouchers].length).to eq(2)
      }.to change(Customer, :count).by(1)
       .and change(CustomerVoucher, :count).by(2)
    end

    it 'skips duplicates and invalid vouchers' do
      result = subject.bulk_distribute_to_customer(
        phone: phone,
        voucher_codes: [ voucher.code, 'INVALID' ],
        voucher_ids: [ voucher.public_id ]
      )
      expect(result[:customer_vouchers].length).to eq(1)
    end
  end

  describe '#distribute_all_to_customer' do
    let!(:voucher2) { create(:voucher, restaurant: restaurant, active_status: true) }

    it 'fails and does NOT create a customer if no active vouchers exist' do
      Voucher.update_all(active_status: false)
      expect {
        result = subject.distribute_all_to_customer(phone: '1111111111')
        expect(result[:success]).to be false
        expect(result[:message]).to include("No active vouchers")
      }.not_to change(Customer, :count)
    end

    it 'creates a new customer with name and email if provided' do
      name = 'Jane Doe'
      email = 'jane@example.com'
      expect {
        subject.distribute_all_to_customer(phone: phone, name: name, email: email)
      }.to change(Customer, :count).by(1)

      customer = Customer.find_by(phone: phone)
      expect(customer.name).to eq(name)
      expect(customer.email).to eq(email)
    end

    it 'gracefully handles existing assignments' do
      customer = create(:customer, restaurant: restaurant, phone: phone)
      cv = create(:customer_voucher, customer: customer, voucher: voucher)

      result = subject.distribute_all_to_customer(phone: phone)
      expect(result[:customer_vouchers].map { |v| v[:public_id] }).to include(cv.public_id)
      expect(result[:customer_vouchers].length).to eq(2)
    end
  end

  describe '#distribute_to_all_customers' do
    let!(:customer1) { create(:customer, restaurant: restaurant) }
    let!(:customer2) { create(:customer, restaurant: restaurant) }

    it 'distributes one voucher to all customers with unique human-readable codes' do
      expect {
        result = subject.distribute_to_all_customers(voucher_code: voucher.code)
        expect(result[:success]).to be true
        expect(result[:inserted_count]).to eq(2)
      }.to change(CustomerVoucher, :count).by(2)

      codes = CustomerVoucher.pluck(:code)
      expect(codes.all?(&:present?)).to be true
      expect(codes.uniq.length).to eq(2)
      expect(codes.first.length).to eq(8)
    end

    it 'skips customers who already have the voucher' do
      create(:customer_voucher, customer: customer1, voucher: voucher)

      result = subject.distribute_to_all_customers(voucher_code: voucher.code)
      expect(result[:inserted_count]).to eq(1) # Only customer2 gets it
    end
  end

  describe '#distribute_to_selected_customers' do
    let!(:voucher2) { create(:voucher, restaurant: restaurant, active_status: true) }
    let!(:customer1) { create(:customer, restaurant: restaurant) }
    let!(:customer2) { create(:customer, restaurant: restaurant) }

    it 'happy path: 2 vouchers × 2 customers = 4 inserts' do
      expect {
        result = subject.distribute_to_selected_customers(
          voucher_public_ids: [ voucher.public_id, voucher2.public_id ],
          customer_public_ids: [ customer1.public_id, customer2.public_id ]
        )
        expect(result[:success]).to be true
        expect(result[:distributed_count]).to eq(4)
      }.to change(CustomerVoucher, :count).by(4)
    end

    it 'is idempotent — calling twice does not duplicate records' do
      args = {
        voucher_public_ids: [ voucher.public_id ],
        customer_public_ids: [ customer1.public_id ]
      }

      subject.distribute_to_selected_customers(**args)

      expect {
        result = subject.distribute_to_selected_customers(**args)
        expect(result[:success]).to be true
        expect(result[:distributed_count]).to eq(0)
      }.not_to change(CustomerVoucher, :count)
    end

    it 'returns success: false when voucher public_ids do not belong to restaurant' do
      other_voucher = create(:voucher)

      result = subject.distribute_to_selected_customers(
        voucher_public_ids: [ other_voucher.public_id ],
        customer_public_ids: [ customer1.public_id ]
      )

      expect(result[:success]).to be false
      expect(result[:message]).to include("No valid vouchers")
    end

    it 'returns success: false when customer public_ids do not belong to restaurant' do
      other_customer = create(:customer)

      result = subject.distribute_to_selected_customers(
        voucher_public_ids: [ voucher.public_id ],
        customer_public_ids: [ other_customer.public_id ]
      )

      expect(result[:success]).to be false
      expect(result[:message]).to include("No valid customers")
    end
  end

  describe '#distribute_all_to_all_customers' do
    let!(:voucher2) { create(:voucher, restaurant: restaurant, active_status: true) }
    let!(:customer1) { create(:customer, restaurant: restaurant) }
    let!(:customer2) { create(:customer, restaurant: restaurant) }

    it 'distributes all vouchers to all customers' do
      expect {
        result = subject.distribute_all_to_all_customers
        expect(result[:success]).to be true
        expect(result[:total_inserted]).to eq(4) # 2 vouchers * 2 customers
      }.to change(CustomerVoucher, :count).by(4)
    end
  end

  describe '#get_customer_vouchers' do
    let(:customer) { create(:customer, restaurant: restaurant, phone: phone) }
    let!(:cv) { create(:customer_voucher, customer: customer, voucher: voucher) }

    it 'returns active vouchers customer_vouchers for the customer by default' do
      result = subject.get_customer_vouchers(phone: phone)
      expect(result[:success]).to be true
      expect(result[:customer_vouchers].first[:public_id]).to eq(cv.public_id)
      expect(result[:customer_vouchers].first[:code]).to eq(cv.code)
      expect(result[:vouchers]).to be_nil
    end

    it 'returns full details if requested' do
      result = subject.get_customer_vouchers(phone: phone, full_details: true)
      expect(result[:success]).to be true
      expect(result[:vouchers].first[:public_id]).to eq(cv.public_id)
      expect(result[:customer_vouchers]).to be_nil
    end

    it 'supports identification by id or public_id' do
      result_by_id = subject.get_customer_vouchers(id: customer.id)
      result_by_pub = subject.get_customer_vouchers(public_id: customer.public_id)

      expect(result_by_id[:customer_vouchers].length).to eq(1)
      expect(result_by_pub[:customer_vouchers].length).to eq(1)
    end

    it 'filters out vouchers that reached redemption limit' do
      voucher.update(max_redemption: 1)
      create(:customer_voucher_redemption, customer_voucher: cv)

      result = subject.get_customer_vouchers(phone: phone)
      expect(result[:customer_vouchers]).to be_empty
    end

    it 'filters out inactive vouchers' do
      voucher.update(active_status: false)
      result = subject.get_customer_vouchers(phone: phone)
      expect(result[:customer_vouchers]).to be_empty
    end
  end
end
