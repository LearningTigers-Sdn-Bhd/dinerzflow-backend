# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Customer, type: :model do
  describe 'loyalty callback' do
    it 'awards account creation points and logs a welcome bonus on create' do
      points = Customers::LoyaltyPointsService::ACCOUNT_CREATED_POINTS
      customer = create(:customer)

      expect(customer.customer_loyalty_point).to be_present
      expect(customer.customer_loyalty_point.current_points).to eq(points)
      expect(customer.customer_loyalty_point_transactions.where(transaction_type: 'earned').pluck(:metadata)).to include(include('event' => 'customer_account_created'))

      log = customer.customer_logs.order(created_at: :desc).first
      expect(log).to have_attributes(
        action_name: 'loyalty_account_created',
        action_description: "Earned #{points} loyalty points: Account created"
      )
    end
  end
end
