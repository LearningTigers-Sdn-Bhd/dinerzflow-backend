# frozen_string_literal: true

require 'rails_helper'

RSpec.describe UserSession, type: :model do
  describe 'associations' do
    it { should belong_to(:user) }
  end

  describe 'validations' do
    subject { build(:user_session) }
    it { should validate_uniqueness_of(:token) }
  end

  describe 'callbacks' do
    it 'generates a token before creation' do
      user = create(:user)
      session = UserSession.create(user: user)
      expect(session.token).to be_present
    end

    it 'sets expiration before creation' do
      user = create(:user)
      session = UserSession.create(user: user)
      expect(session.expires_at).to be_present
      expect(session.last_active_at).to be_present
    end
  end

  describe '#expired?' do
    it 'returns true if expires_at is in the past' do
      session = build(:user_session, expires_at: 1.hour.ago)
      expect(session.expired?).to be true
    end

    it 'returns false if expires_at is in the future' do
      session = build(:user_session, expires_at: 1.hour.from_now)
      expect(session.expired?).to be false
    end
  end
end
