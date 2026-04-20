# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Customer, type: :model do
  describe 'loyalty callback' do
    it 'awards account creation points and logs a welcome bonus on create' do
      customer = create(:customer)

      expect(customer.customer_loyalty_point).to be_present
      expect(customer.customer_loyalty_point.current_points).to eq(300)
      expect(customer.customer_loyalty_point_transactions.where(transaction_type: 'earned').pluck(:metadata)).to include(include('event' => 'customer_account_created'))

      log = customer.customer_logs.order(created_at: :desc).first
      expect(log).to have_attributes(
        action_name: 'received welcome bonus',
        action_description: 'Received 300 loyalty points for new customer signup'
      )
    end
  end
end
