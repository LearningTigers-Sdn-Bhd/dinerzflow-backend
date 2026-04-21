# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AutoReservationService, type: :service do
  let(:restaurant) { create(:restaurant) }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }
  let(:section) { create(:section, restaurant: restaurant) }
  let!(:table1) { create(:table, section: section, capacity: 2, pos_x: 0, pos_y: 0) }
  let!(:table2) { create(:table, section: section, capacity: 4, pos_x: 10, pos_y: 10) }
  let!(:table3) { create(:table, section: section, capacity: 2, pos_x: 5, pos_y: 5) }

  let(:customer_params) do
    {
      name: 'John Doe',
      email: 'john@example.com',
      phone: '1234567890'
    }
  end

  let(:reservation_params) do
    {
      party_size: 2,
      date: (Date.today + 1.day).to_s,
      shift: 'lunch',
      notes: 'Anniversary'
    }
  end

  subject { described_class.new(restaurant_id: restaurant.id) }

  describe '#book_init' do
    let(:phone) { '1234567890' }

    context 'when customer exists' do
      before { create(:customer, restaurant: restaurant, phone: phone) }

      it 'returns exists: true' do
        result = subject.book_init(phone: phone)
        expect(result[:exists]).to be true
      end
    end

    context 'when customer does not exist' do
      it 'returns exists: false' do
        result = subject.book_init(phone: '9999999999')
        expect(result[:exists]).to be false
      end
    end
  end

  describe '#auto_book' do
    context 'when customer exists and only phone is provided' do
      let!(:existing_customer) { create(:customer, restaurant: restaurant, phone: '1234567890', name: 'Original Name') }
      let(:minimal_customer_params) { { phone: '1234567890' } }

      it 'uses the existing customer and does not change their name' do
        result = subject.auto_book(customer_params: minimal_customer_params, reservation_params: reservation_params)
        puts "DEBUG MESSAGE: #{result[:message]}" if !result[:success]
        expect(result[:success]).to be true
        expect(result[:reservation].customer).to eq(existing_customer)
        expect(existing_customer.reload.name).to eq('Original Name')

        initial = Customers::LoyaltyPointsService::ACCOUNT_CREATED_POINTS
        res_points = Customers::LoyaltyPointsService::RESERVATION_CREATED_POINTS
        expect(existing_customer.customer_loyalty_point.current_points).to eq(initial + res_points)
      end
    end

    context 'when customer does not exist and name is missing' do
      let(:no_name_params) { { phone: '9998887776' } }

      it 'creates a customer with a fallback name' do
        expect {
          subject.auto_book(customer_params: no_name_params, reservation_params: reservation_params)
        }.to change(Customer, :count).by(1)
        expect(Customer.last.name).to eq('New Guest')

        initial = Customers::LoyaltyPointsService::ACCOUNT_CREATED_POINTS
        res_points = Customers::LoyaltyPointsService::RESERVATION_CREATED_POINTS
        expect(Customer.last.customer_loyalty_point.current_points).to eq(initial + res_points)
      end
    end

    context 'when a best fit table exists' do
      it 'assigns the smallest single table that fits' do
        result = subject.auto_book(customer_params: customer_params, reservation_params: reservation_params)
        expect(result[:success]).to be true
        expect(result[:reservation].tables).to include(table1)
        expect(result[:reservation].start_time.hour).to eq(11) # Should pick the first slot of lunch
        expect(result[:message]).to match(/successful/)

        initial = Customers::LoyaltyPointsService::ACCOUNT_CREATED_POINTS
        res_points = Customers::LoyaltyPointsService::RESERVATION_CREATED_POINTS
        expect(result[:reservation].customer.customer_loyalty_point.current_points).to eq(initial + res_points)
      end
    end

    context 'when no single table fits' do
      let(:reservation_params) { super().merge(party_size: 6) }

      it 'combines nearest tables' do
        result = subject.auto_book(customer_params: customer_params, reservation_params: reservation_params)
        expect(result[:success]).to be true
        expect(result[:reservation].tables.count).to be >= 2
        expect(result[:message]).to match(/successful/)
      end
    end

    context 'when the shift is full' do
      it 'returns failure message' do
        # Mark all tables as unavailable
        Table.update_all(maintenance_status: true)

        result = subject.auto_book(customer_params: customer_params, reservation_params: reservation_params)
        expect(result[:success]).to be false
        expect(result[:message]).to match(/couldn't find any available tables/)
      end
    end
  end

  describe '#fetch_active_by_phone' do
    let(:customer) { create(:customer, restaurant: restaurant, phone: '1234567890') }
    let!(:reservation) { create(:reservation, customer: customer, status: :confirmed, start_time: Time.current + 1.day) }

    context 'when active bookings exist' do
      it 'returns formatted reservations' do
        result = subject.fetch_active_by_phone('1234567890')
        expect(result[:success]).to be true
        expect(result[:data].first[:id]).to eq(reservation.id)
        expect(result[:data].first[:label]).to match(/#{reservation.start_time.strftime('%B %d, %Y')}/)
      end
    end

    context 'when no active bookings exist' do
      it 'returns failure message' do
        result = subject.fetch_active_by_phone('9999999999')
        expect(result[:success]).to be false
        expect(result[:message]).to match(/don't have any active bookings/)
      end
    end
  end

  describe '#cancel_booking' do
    let(:customer) { create(:customer, restaurant: restaurant) }
    let(:reservation) { create(:reservation, customer: customer, status: :confirmed) }

    it 'updates reservation status to cancelled' do
      result = subject.cancel_booking(reservation.id)
      expect(result[:success]).to be true
      expect(reservation.reload.status).to eq('cancelled')
      expect(result[:message]).to match(/successfully cancelled/)
      expect(result[:message]).to match(/#{reservation.start_time.strftime('%B %d, %Y')}/)
    end
  end
end
