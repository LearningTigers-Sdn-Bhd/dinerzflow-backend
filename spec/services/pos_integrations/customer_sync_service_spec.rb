# frozen_string_literal: true

require "rails_helper"

RSpec.describe PosIntegrations::CustomerSyncService do
  let(:restaurant) { create(:restaurant) }
  let(:brand) { "loyverse" }
  let(:service) { described_class.new(restaurant, brand) }

  describe "#sync" do
    let(:ext_customer) do
      {
        "id" => "ext_123",
        "name" => "External User",
        "email" => "ext@example.com",
        "phone_number" => "+123456789"
      }
    end

    context "when customer does not exist in DinerzFlow" do
      it "creates a new customer and links it" do
        expect {
          service.sync(ext_customer)
        }.to change(Customer, :count).by(1)
         .and change(CustomerSyncedId, :count).by(1)

        customer = Customer.last
        expect(customer.name).to eq("External User")
        expect(customer.email).to eq("ext@example.com")
        expect(customer.phone).to eq("+123456789")

        synced_id = CustomerSyncedId.last
        expect(synced_id.external_id).to eq("ext_123")
        expect(synced_id.brand_name).to eq(brand)
      end
    end

    context "when customer exists with same email but no synced ID" do
      let!(:existing_customer) { create(:customer, restaurant: restaurant, email: "ext@example.com", name: "Old Name") }

      it "links to the existing customer and updates their info" do
        expect {
          service.sync(ext_customer)
        }.to_not change(Customer, :count)
        
        expect(CustomerSyncedId.count).to eq(1)

        existing_customer.reload
        expect(existing_customer.name).to eq("External User")
        expect(CustomerSyncedId.last.customer).to eq(existing_customer)
      end
    end

    context "when customer exists with same phone but no synced ID" do
      let!(:existing_customer) { create(:customer, restaurant: restaurant, phone: "+123456789", email: nil) }

      it "links to the existing customer" do
        expect {
          service.sync(ext_customer)
        }.to change(CustomerSyncedId, :count).by(1)
        
        expect(Customer.count).to eq(1)

        expect(CustomerSyncedId.last.customer).to eq(existing_customer)
        expect(existing_customer.reload.email).to eq("ext@example.com")
      end
    end

    context "when customer already has a synced ID for this brand" do
      let!(:existing_customer) { create(:customer, restaurant: restaurant) }
      let!(:synced_id) { create(:customer_synced_id, customer: existing_customer, brand_name: brand, external_id: "ext_123") }

      it "updates the existing customer and doesn't create a new link" do
        expect {
          service.sync(ext_customer)
        }.to_not change(Customer, :count)
        
        expect(CustomerSyncedId.count).to eq(1)

        expect(existing_customer.reload.name).to eq("External User")
      end
    end
  end
end
