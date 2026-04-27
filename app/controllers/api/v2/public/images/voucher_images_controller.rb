# frozen_string_literal: true

module Api
  module V2
    module Public
      module Images
        class VoucherImagesController < BaseController
          def show
            cv = CustomerVoucher.find_by!(public_id: params[:id])
            voucher = cv.voucher
            voucher_updated_at = (voucher.updated_at.to_f * 1000).to_i

            render_success(data: {
              id: cv.public_id,
              code: cv.code,
              customer_name: cv.customer.name,
              voucher_name: voucher.name,
              voucher_code: voucher.code,
              voucher_type: voucher.voucher_type,
              value: voucher.value,
              restaurant_name: voucher.restaurant.name,
              valid_until: voucher.valid_until,
              redeem_count: cv.redeem_count,
              max_redemption: voucher.max_redemption,
              image_url: voucher.image.attached? ? rails_blob_url(voucher.image, host: request.host, protocol: request.protocol, port: request.port) : nil,
              updated_at: voucher_updated_at,
              voucher_updated_at: voucher_updated_at
            })
          end

          def preview
            voucher = Voucher.find_by!(public_id: params[:id])
            voucher_updated_at = (voucher.updated_at.to_f * 1000).to_i

            render_success(data: {
              id: voucher.public_id,
              code: "XXXX-XXXX",
              customer_name: "Guest Name",
              voucher_name: voucher.name,
              voucher_code: voucher.code,
              voucher_type: voucher.voucher_type,
              value: voucher.value,
              restaurant_name: voucher.restaurant.name,
              valid_until: voucher.valid_until,
              redeem_count: 0,
              max_redemption: voucher.max_redemption,
              image_url: voucher.image.attached? ? rails_blob_url(voucher.image, host: request.host, protocol: request.protocol, port: request.port) : nil,
              updated_at: voucher_updated_at,
              voucher_updated_at: voucher_updated_at
            })
          end
        end
      end
    end
  end
end
