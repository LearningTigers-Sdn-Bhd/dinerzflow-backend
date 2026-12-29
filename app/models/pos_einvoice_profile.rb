# frozen_string_literal: true

# Who the restaurant is to LHDN, and its MyInvois API login.
class PosEinvoiceProfile < ApplicationRecord
  belongs_to :restaurant

  encrypts :client_secret

  enum :environment, { sandbox: 0, production: 1 }, validate: true

  with_options if: :enabled? do
    validates :client_id, :client_secret, :legal_name, :registration_number, :business_activity, :address, :city, presence: true
    validates :tin, format: { with: /\A[A-Z]{1,2}\d{8,12}\z/, message: "must be letters then digits, such as C12345678900" }
    validates :msic_code, format: { with: /\A\d{5}\z/, message: "must be 5 digits, such as 56101" }
    validates :postcode, format: { with: /\A\d{5}\z/, message: "must be 5 digits" }
    validates :state_code, inclusion: { in: Pos::Einvoicing::STATE_CODES }
    validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }
    validates :phone, format: { with: Pos::Einvoicing::PHONE }
  end
end
