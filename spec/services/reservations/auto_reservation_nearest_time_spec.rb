# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AutoReservationService, type: :service do
  let(:restaurant) { create(:restaurant) }
  let!(:feature) { create(:restaurant_feature, restaurant: restaurant, feature: :table_reservation) }
  let(:section) { create(:section, restaurant: restaurant) }
  let!(:table) { create(:table, section: section, capacity: 4) }

  let(:customer_params) { { name: 'John Doe', phone: '1234567890' } }
  let(:reservation_date) { (Date.today + 1.day) }
  let(:preferred_time) { '12:00' }
  let(:reservation_params) do
    {
      party_size: 2,
      date: reservation_date.to_s,
      preferred_time: preferred_time,
      shift: 'lunch'
    }
  end

  subject { described_class.new(restaurant_id: restaurant.id) }

  describe '#auto_book with nearest time recommendation' do
    context 'when exact time and previous slot are fully booked but next slot is available' do
      before do
        # Book the table for the exact preferred time (12:00)
        start_12 = Time.zone.parse("#{reservation_date} #{preferred_time}")
        create(:reservation, customer: create(:customer, restaurant: restaurant), 
               tables: [table], start_time: start_12, end_time: start_12 + 60.minutes, status: :confirmed)
        
        # Book the previous slot (11:00)
        start_11 = start_12 - 60.minutes
        create(:reservation, customer: create(:customer, restaurant: restaurant), 
               tables: [table], start_time: start_11, end_time: start_11 + 60.minutes, status: :confirmed)
      end

      it 'suggests only the next available time using singular phrasing' do
        result = subject.auto_book(customer_params: customer_params, reservation_params: reservation_params)
        
        expect(result[:success]).to be false
        expect(result[:message]).to include("There is an available table on the below slot.")
        expect(result[:message]).to match(/- .+, \d+(st|nd|rd|th) .+ on 13:00/)
        expect(result[:message]).not_to include("11:00")
      end
    end

    context 'when both adjacent slots are available' do
      it 'suggests both slots using plural phrasing' do
        # Book only the exact time
        start_time = Time.zone.parse("#{reservation_date} #{preferred_time}")
        create(:reservation, customer: create(:customer, restaurant: restaurant), 
               tables: [table], start_time: start_time, end_time: start_time + 60.minutes, status: :confirmed)

        result = subject.auto_book(customer_params: customer_params, reservation_params: reservation_params)
        
        expect(result[:message]).to include("There are available tables on the below slots. Please select one if suitable:")
        expect(result[:message]).to match(/- .+, \d+(st|nd|rd|th) .+ on 11:00/)
        expect(result[:message]).to match(/- .+, \d+(st|nd|rd|th) .+ on 13:00/)
      end
    end

    context 'when exact time and next slot are booked but previous slot is available' do
      before do
        # Book exact time (12:00)
        start_12 = Time.zone.parse("#{reservation_date} 12:00")
        create(:reservation, customer: create(:customer, restaurant: restaurant), 
               tables: [table], start_time: start_12, end_time: start_12 + 60.minutes, status: :confirmed)
        
        # Book next slot (13:00)
        start_13 = Time.zone.parse("#{reservation_date} 13:00")
        create(:reservation, customer: create(:customer, restaurant: restaurant), 
               tables: [table], start_time: start_13, end_time: start_13 + 60.minutes, status: :confirmed)
      end

      it 'suggests the previous available time (-60 mins)' do
        result = subject.auto_book(customer_params: customer_params, reservation_params: reservation_params)
        
        expect(result[:success]).to be false
        expect(result[:message]).to match(/- .+, \d+(st|nd|rd|th) .+ on 11:00/)
        expect(result[:message]).not_to match(/- .+, \d+(st|nd|rd|th) .+ on 13:00/)
      end
    end

    context 'when all adjacent slots are booked' do
      before do
        # Book 11:00, 12:00, 13:00
        [60, 0, -60].each do |offset|
          start_time = Time.zone.parse("#{reservation_date} 12:00") + offset.minutes
          create(:reservation, customer: create(:customer, restaurant: restaurant), 
                 tables: [table], start_time: start_time, end_time: start_time + 60.minutes, status: :confirmed)
        end
      end

      it 'returns the standard failure message' do
        result = subject.auto_book(customer_params: customer_params, reservation_params: reservation_params)
        
        expect(result[:success]).to be false
        expect(result[:message]).to include("I'm sorry, but we don't have any tables available at exactly *12:00*")
        expect(result[:message]).not_to include("We suggested")
      end
    end

    context 'when suggested time would be in the past' do
      let(:reservation_date) { Date.today }
      let(:preferred_time) { (Time.current + 40.minutes).strftime("%H:%M") } # Slightly in the future

      before do
        # Book the preferred time
        start_time = Time.zone.parse("#{reservation_date} #{preferred_time}")
        create(:reservation, customer: create(:customer, restaurant: restaurant), 
               tables: [table], start_time: start_time, end_time: start_time + 60.minutes, status: :confirmed)
      end

      it 'does not suggest a time in the past' do
        # -60 mins from now+40m would be 20 mins ago.
        # +60 mins should be fine if within boundaries.
        
        # We also need to book the +60m slot to see it fail suggesting anything if -60m is past and +60m is booked
        start_future = Time.zone.parse("#{reservation_date} #{preferred_time}") + 60.minutes
        create(:reservation, customer: create(:customer, restaurant: restaurant), 
               tables: [table], start_time: start_future, end_time: start_future + 60.minutes, status: :confirmed)

        result = subject.auto_book(customer_params: customer_params, reservation_params: reservation_params)
        expect(result[:message]).not_to include("We suggested")
      end
    end
  end
end
