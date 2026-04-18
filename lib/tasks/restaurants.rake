# frozen_string_literal: true

require "prawn"

namespace :restaurants do
  desc "Update restaurants and team members seed"
  task seed_v2: :environment do
    puts "Deleting all customers, restaurants and restaurant assignments..."
    Restaurant.destroy_all

    puts "Creating 10 owners..."
    malaysian_names = [
      "Ahmad Fauzi", "Nurul Izzah", "Siti Aminah", "Mohd Ridzuan", "Zulhairi Ariffin",
      "Lee Wei Kiat", "Tan Mei Ling", "Chong Kah Weng", "Wong Zi Jian", "Lim Wei Ting",
      "Vimal Kumar", "Ananthi Devi", "Pravin Raj", "Kavitha Krishnan", "Suresh Naidu",
      "Awangku Daniel", "Dayangku Izzati", "Watson Nyambek", "Iliya Syafiqah", "Joshua Liew",
      "Jonathan Ding", "Clarice Lojingau", "Maximus Ongkili", "Evaristus Gungkit", "Jolumin Guntabid",
      "Awang Tajuddin", "Dayang Aminah", "Pengiran Matusin", "Kassim Awang", "Mariam Pengiran"
    ]

    organizers = []
    10.times do |i|
      name = malaysian_names[i]
      email = "#{name.parameterize.gsub('-', '_')}@dinerzflow.my"
      u = User.find_or_initialize_by(email: email)
      u.name = name
      u.password = "12345678"
      u.password_confirmation = "12345678"
      u.phone_number = "+601#{rand(2..9)}#{rand(1000000..9999999)}"
      u.role = :member
      u.save!
      organizers << u
      puts "Owner: #{email} / 12345678"
    end

    adjectives = %w[Seri Mutiara Gemilang Harmoni Indah Cahaya Megah Utama Jaya Aman]
    nouns = %w[Rasa Selera Hidangan Dapur Warung Kedai Kopitiam Kafe Restoran Makan]
    districts = %w[Bangsar Subang Ampang Cheras Damansara Puchong Klang Kajang Kepong Gombak]

    puts "Creating 10 restaurants and assigning teams..."
    10.times do |i|
      name = "#{adjectives[i % adjectives.size]} #{nouns[i % nouns.size]} #{districts[i % districts.size]}"
      slug = name.parameterize

      restaurant = Restaurant.create!(
        name: name,
        slug: "#{slug}-#{SecureRandom.hex(2)}",
        description: "Autentik malaysian experience at #{name}",
        active_status: true,
        payment_status: [ true, false ].sample,
        timezone: "Asia/Kuala_Lumpur"
      )

      # 0. Create Restaurant Features (Skip table_reservation as requested)
      RestaurantFeature.create!(restaurant: restaurant, feature: :surprise_mechanics, config: { enabled: true })
      RestaurantFeature.create!(restaurant: restaurant, feature: :expose_api_docs, config: { enabled: [ true, false ].sample })

      # 0.1 Create Custom Labels
      labels = [
        CustomLabel.create!(restaurant: restaurant, label: "Dietary Preference"),
        CustomLabel.create!(restaurant: restaurant, label: "Membership Level")
      ]

      # 0.2 Create Recommendations
      3.times do |r|
        recommendation = RestaurantRecommendation.create!(
          restaurant: restaurant,
          name: "Recommendation #{r + 1}",
          message: "Try our signature dish ##{r + 1}! It's a local favorite.",
          media_type: :pdf,
          send_order: r + 1
        )

        # Create a valid PDF using Prawn
        Tempfile.create([ "menu", ".pdf" ]) do |file|
          Prawn::Document.generate(file.path) do
            text "Main Menu", size: 30, style: :bold, align: :center
            move_down 20
            text "menu is delicious and locally sourced."
          end
          file.rewind
          recommendation.document.attach(
            io: File.open(file.path),
            filename: "menu_#{r + 1}.pdf",
            content_type: "application/pdf"
          )
        end
      end

      # 1. Assign Organizer as Owner
      RestaurantUser.create!(
        restaurant: restaurant,
        user: organizers[i],
        role: :owner
      )

      # 2. Create 1 Admin
      admin_name = malaysian_names.sample
      admin_email = "admin_#{slug.gsub('-', '_')}@dinerzflow.my"
      admin_user = User.find_or_initialize_by(email: admin_email)
      admin_user.name = admin_name
      admin_user.password = "12345678"
      admin_user.password_confirmation = "12345678"
      admin_user.phone_number = "+601#{rand(2..9)}#{rand(1000000..9999999)}"
      admin_user.role = :member
      admin_user.save!
      RestaurantUser.create!(restaurant: restaurant, user: admin_user, role: :admin)

      # 3. Create 2-3 Members
      member_users = []
      member_count = rand(2..3)
      member_count.times do |m|
        member_name = malaysian_names.sample
        member_email = "staff#{m + 1}_#{slug.gsub('-', '_')}@dinerzflow.my"
        member_user = User.find_or_initialize_by(email: member_email)
        member_user.name = member_name
        member_user.password = "12345678"
        member_user.password_confirmation = "12345678"
        member_user.phone_number = "+601#{rand(2..9)}#{rand(1000000..9999999)}"
        member_user.role = :member
        member_user.save!
        member_users << member_user
        RestaurantUser.find_or_create_by!(restaurant: restaurant, user: member_user) do |ru|
          ru.role = :member
        end
      end

      # 4. Create 5 Customers
      customers = []
      5.times do |c|
        customer = Customer.create!(
          restaurant: restaurant,
          name: "#{malaysian_names.sample} [Customer]",
          email: "customer#{c + 1}_#{slug.gsub('-', '_')}@dinerzflow.my",
          phone: "+601#{rand(2..9)}#{rand(1000000..9999999)}",
          gender: %w[male female other].sample,
          age: rand(18..65)
        )
        customers << customer

        # Assign random labels
        CustomerLabel.create!(
          customer: customer,
          custom_label: labels[0],
          value: %w[No-Beef Vegetarian Spicy-Lover Halal].sample
        )
        CustomerLabel.create!(
          customer: customer,
          custom_label: labels[1],
          value: %w[Bronze Silver Gold Platinum].sample
        )

        # 4.1 Create some Reviews
        if [ true, false, true ].sample # 66% chance to have a review
          CustomerReview.create!(
            customer: customer,
            star: rand(3..5),
            message: [ "Sedap sangat!", "Best service ever.", "Will come again next time.", "Makanan sampai cepat.", "Highly recommended for families." ].sample,
            completed_at: Time.current - rand(1..60).days
          )
        end
      end

      # 5. Create 3 Vouchers
      voucher_types = [
        { type: :percentage, name: "10% Discount", code: "DISC10", value: 10.0, desc: "Get 10% off your total bill." },
        { type: :percentage, name: "20% Discount", code: "DISC20", value: 20.0, desc: "Get 20% off your total bill." },
        { type: :fixed, name: "RM5 Off", code: "MINUS5", value: 5.0, desc: "Get RM5 off your order." },
        { type: :fixed, name: "RM10 Off", code: "MINUS10", value: 10.0, desc: "Get RM10 off your order." },
        { type: :free_items, name: "Free Sirap Bandung", code: "FREEDRINK", value: nil, desc: "Get a free Sirap Bandung with any meal." }
      ]

      vouchers = []
      3.times do
        v_data = voucher_types.sample
        is_limited = [ true, false ].sample
        vouchers << Voucher.create!(
          restaurant: restaurant,
          name: v_data[:name],
          code: "#{v_data[:code]}_#{SecureRandom.hex(3).upcase}",
          voucher_type: v_data[:type],
          value: v_data[:value],
          description: v_data[:desc],
          max_redemption: rand(1..5),
          is_limited: is_limited,
          count_limit: is_limited ? rand(50..200) : nil,
          valid_from: Time.current,
          valid_until: Time.current + rand(1..6).months,
          active_status: true,
          is_public: [ true, false ].sample
        )
      end

      # 6. Distribute and Redeem Vouchers
      customers.each do |customer|
        # Assign 1-2 random vouchers to each customer
        vouchers.sample(rand(1..2)).each do |voucher|
          cv = CustomerVoucher.create!(
            customer: customer,
            voucher: voucher,
            code: "#{voucher.code}-#{customer.id}-#{SecureRandom.hex(2).upcase}"
          )

          # Randomly redeem some vouchers
          next unless [ true, false ].sample

          redeems = rand(1..cv.voucher.max_redemption)
          redeems.times do
            CustomerVoucherRedemption.create!(
              customer_voucher: cv,
              redeemer: [ organizers[i], admin_user, member_users.sample ].sample,
              redeemed_at: Time.current - rand(1..30).days
            )
          end
        end
      end
    end

    puts "Seed completed successfully!"
    puts "Created: 10 Restaurants, 10 Owners, 10 Admins, ~25 Members, 50 Customers, and 30 Vouchers."
    puts "ALL PASSWORDS ARE: 12345678"
  end
end
