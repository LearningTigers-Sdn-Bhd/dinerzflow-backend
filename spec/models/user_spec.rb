# frozen_string_literal: true

require 'rails_helper'

RSpec.describe User, type: :model do
  describe 'associations' do
    it { should have_many(:user_sessions) }
  end

  describe 'jwt revocation strategy' do
    it 'uses Null strategy' do
      expect(described_class.jwt_revocation_strategy).to eq(Devise::JWT::RevocationStrategies::Null)
    end
  end

  describe 'roles' do
    it 'defines expected role values' do
      expect(described_class.roles).to eq(
        'member' => 0,
        'super_admin' => 1,
        'admin' => 2,
        'organizer' => 3
      )
    end
  end
end
