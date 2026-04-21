# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Customers::LoyaltyPointsService, type: :service do
  let(:restaurant) { create(:restaurant) }
  let(:customer) { create(:customer, restaurant: restaurant) }

  # Customer starts with ACCOUNT_CREATED_POINTS due to account_created bonus
  let(:initial_points) { Customers::LoyaltyPointsService::ACCOUNT_CREATED_POINTS }

  subject(:service) { described_class.new(customer: customer) }

  describe '#trigger_action' do
    it 'awards points based on registry' do
      customer
      expect {
        result = service.trigger_action(:account_created) # already awarded once
        expect(result[:success]).to be true
        expect(result[:awarded]).to be false
      }.not_to change(CustomerLoyaltyPointTransaction, :count)
    end

    it 'awards dynamic points for voucher_redeemed' do
      customer
      redemption = create(:customer_voucher_redemption)
      expect {
        result = service.trigger_action(:voucher_redeemed, source: redemption, points: 50)
        expect(result[:success]).to be true
        expect(result[:loyalty_points][:current_points]).to eq(initial_points + 50)
      }.to change(CustomerLoyaltyPointTransaction, :count).by(1)
    end

    it 'awards points for registry defined actions' do
      customer
      points = Customers::LoyaltyPointsService::REVIEW_SUBMITTED_POINTS
      expected_change = points > 0 ? 1 : 0
      expect {
        result = service.trigger_action(:review_submitted)
        expect(result[:success]).to be true
        expect(result[:loyalty_points][:current_points]).to eq(initial_points + points)
      }.to change(CustomerLoyaltyPointTransaction, :count).by(expected_change)
    end
  end

  describe '#earn_points' do
    it 'creates a loyalty transaction, summary row, and customer log' do
      customer

      expect {
        result = service.earn_points(points: 25, note: 'Review reward')

        expect(result[:success]).to be true
        expect(result[:loyalty_points]).to include(
          current_points: initial_points + 25,
          lifetime_earned_points: initial_points + 25,
          lifetime_redeemed_points: 0,
          lifetime_expired_points: 0
        )
      }.to change(CustomerLoyaltyPointTransaction, :count).by(1)
        .and change(CustomerLoyaltyPoint, :count).by(0)
        .and change(CustomerLog, :count).by(1)

      expect(customer.reload.customer_loyalty_point.current_points).to eq(initial_points + 25)
      expect(customer.customer_logs.order(created_at: :desc).first.action_name).to eq('loyalty_points_earned')
    end

    it 'supports custom customer log text' do
      result = service.earn_points(
        points: 25,
        note: 'Review reward',
        log_action_name: 'received welcome bonus',
        log_action_description: 'Received 25 loyalty points for new customer signup'
      )

      expect(result[:success]).to be true
      expect(customer.customer_logs.order(created_at: :desc).first).to have_attributes(
        action_name: 'received welcome bonus',
        action_description: 'Received 25 loyalty points for new customer signup'
      )
    end
  end

  describe '#redeem_points' do
    before do
      customer
      customer.customer_loyalty_point.update!(
        current_points: 40,
        lifetime_earned_points: 40,
        lifetime_redeemed_points: 0,
        lifetime_expired_points: 0
      )
    end

    it 'deducts points and records the redemption' do
      expect {
        result = service.redeem_points(points: 15, note: 'Voucher redemption')

        expect(result[:success]).to be true
        expect(result[:loyalty_points][:current_points]).to eq(25)
        expect(result[:loyalty_points][:lifetime_redeemed_points]).to eq(15)
      }.to change(CustomerLoyaltyPointTransaction, :count).by(1)
        .and change(CustomerLog, :count).by(1)

      summary = customer.reload.customer_loyalty_point
      expect(summary.current_points).to eq(25)
      expect(summary.lifetime_redeemed_points).to eq(15)
    end

    it 'blocks redemption when the customer does not have enough points' do
      expect {
        result = service.redeem_points(points: 50)

        expect(result).to eq(success: false, message: 'Insufficient loyalty points.')
      }.not_to change(CustomerLoyaltyPointTransaction, :count)

      expect(customer.reload.customer_loyalty_point.current_points).to eq(40)
    end
  end

  describe '#expire_points' do
    before do
      customer
      customer.customer_loyalty_point.update!(
        current_points: 30,
        lifetime_earned_points: 30,
        lifetime_redeemed_points: 0,
        lifetime_expired_points: 0
      )
    end

    it 'moves points from current to expired totals' do
      result = service.expire_points(points: 12, note: 'Monthly expiry')

      expect(result[:success]).to be true
      expect(customer.reload.customer_loyalty_point).to have_attributes(
        current_points: 18,
        lifetime_expired_points: 12
      )
    end
  end

  describe '#adjust_points' do
    before do
      customer
      customer.customer_loyalty_point.update!(
        current_points: 20,
        lifetime_earned_points: 20,
        lifetime_redeemed_points: 0,
        lifetime_expired_points: 0
      )
    end

    it 'supports positive adjustments' do
      result = service.adjust_points(points_delta: 5, note: 'Manual correction')

      expect(result[:success]).to be true
      expect(customer.reload.customer_loyalty_point).to have_attributes(
        current_points: 25,
        lifetime_earned_points: 25,
        lifetime_redeemed_points: 0
      )
      expect(result[:transaction][:metadata]).to include('points_delta' => 5)
    end

    it 'supports negative adjustments without allowing negative balances' do
      result = service.adjust_points(points_delta: -8, note: 'Manual correction')

      expect(result[:success]).to be true
      expect(customer.reload.customer_loyalty_point).to have_attributes(
        current_points: 12,
        lifetime_redeemed_points: 8
      )
    end

    it 'blocks negative adjustments that exceed the current balance' do
      expect {
        result = service.adjust_points(points_delta: -25)

        expect(result).to eq(success: false, message: 'Insufficient loyalty points.')
      }.not_to change(CustomerLoyaltyPointTransaction, :count)

      expect(customer.reload.customer_loyalty_point.current_points).to eq(20)
    end
  end

  describe '#earn_points_once' do
    let(:reservation) { create(:reservation, customer: customer) }

    it 'awards points only once for the same source event' do
      first_result = service.earn_points_once(
        points: 50,
        event: 'reservation_created_custom',
        source: reservation,
        note: 'Reservation created'
      )

      expect(first_result[:success]).to be true
      expect(first_result[:awarded]).to be true

      expect {
        second_result = service.earn_points_once(
          points: 50,
          event: 'reservation_created_custom',
          source: reservation,
          note: 'Reservation created'
        )

        expect(second_result[:success]).to be true
        expect(second_result[:awarded]).to be false
      }.not_to change(CustomerLoyaltyPointTransaction, :count)

      expect(customer.reload.customer_loyalty_point.current_points).to eq(initial_points + 50)
    end
  end

  describe '#earn_points_once_ever' do
    it 'awards points only once per customer event' do
      first_result = service.earn_points_once_ever(
        points: 300,
        event: 'welcome_bonus_custom',
        note: 'Welcome bonus'
      )

      expect(first_result[:success]).to be true
      expect(first_result[:awarded]).to be true

      expect {
        second_result = service.earn_points_once_ever(
          points: 300,
          event: 'welcome_bonus_custom',
          note: 'Welcome bonus'
        )

        expect(second_result[:success]).to be true
        expect(second_result[:awarded]).to be false
      }.not_to change(CustomerLoyaltyPointTransaction, :count)

      expect(customer.reload.customer_loyalty_point.current_points).to eq(initial_points + 300)
    end
  end

  describe '#earn_points_once_per_day' do
    it 'awards points once per day for the same event' do
      first_result = service.earn_points_once_per_day(
        points: 10,
        event: 'recommendations_viewed_custom',
        award_date: Date.new(2026, 4, 20),
        note: 'Recommendations viewed'
      )

      expect(first_result[:success]).to be true
      expect(first_result[:awarded]).to be true

      expect {
        second_result = service.earn_points_once_per_day(
          points: 10,
          event: 'recommendations_viewed_custom',
          award_date: '2026-04-20',
          note: 'Recommendations viewed'
        )

        expect(second_result[:success]).to be true
        expect(second_result[:awarded]).to be false
      }.not_to change(CustomerLoyaltyPointTransaction, :count)

      expect {
        next_day_result = service.earn_points_once_per_day(
          points: 10,
          event: 'recommendations_viewed_custom',
          award_date: '2026-04-21',
          note: 'Recommendations viewed'
        )

        expect(next_day_result[:success]).to be true
        expect(next_day_result[:awarded]).to be true
      }.to change(CustomerLoyaltyPointTransaction, :count).by(1)

      expect(customer.reload.customer_loyalty_point.current_points).to eq(initial_points + 20)
    end
  end
end
