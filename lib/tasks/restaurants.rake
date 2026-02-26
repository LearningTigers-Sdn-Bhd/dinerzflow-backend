namespace :restaurants do
  desc "Update restaurants and team members seed"
  task seed_v2: :environment do
    puts "Deleting all restaurants and restaurant assignments..."
    RestaurantUser.delete_all
    Restaurant.delete_all

    puts "Creating 10 organizers..."
    malaysian_names = [
      "Ahmad Fauzi", "Nurul Izzah", "Siti Aminah", "Mohd Ridzuan", "Lee Wei Kiat",
      "Tan Mei Ling", "Vimal Kumar", "Ananthi Devi", "Chong Kah Weng", "Zulhairi Ariffin"
    ]
    
    organizers = []
    10.times do |i|
      name = malaysian_names[i]
      email = "#{name.parameterize.gsub('-', '.')}@dinerzflow.my"
      u = User.find_or_initialize_by(email: email)
      u.name = name
      u.password = "12345678"
      u.password_confirmation = "12345678"
      u.phone_number = "+601#{rand(2..9)}#{rand(1000000..9999999)}"
      u.role = :organizer
      u.save!
      organizers << u
      puts "Organizer: #{email} / 12345678"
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
        payment_status: [true, false].sample
      )

      # 1. Assign Organizer as Owner
      RestaurantUser.create!(
        restaurant: restaurant,
        user: organizers[i],
        role: :owner
      )

      # 2. Create 1 Admin
      admin_name = "Admin #{malaysian_names.sample.split(' ').last}"
      admin_email = "admin.#{slug.gsub('-', '.')}@dinerzflow.my"
      admin_user = User.find_or_initialize_by(email: admin_email)
      admin_user.name = admin_name
      admin_user.password = "12345678"
      admin_user.password_confirmation = "12345678"
      admin_user.phone_number = "+601#{rand(2..9)}#{rand(1000000..9999999)}"
      admin_user.role = :member
      admin_user.save!
      RestaurantUser.create!(restaurant: restaurant, user: admin_user, role: :admin)

      # 3. Create 2-3 Members
      member_count = rand(2..3)
      member_count.times do |m|
        member_name = "Staff #{malaysian_names.sample.split(' ').last}"
        member_email = "staff#{m + 1}.#{slug.gsub('-', '.')}@dinerzflow.my"
        member_user = User.find_or_initialize_by(email: member_email)
        member_user.name = member_name
        member_user.password = "12345678"
        member_user.password_confirmation = "12345678"
        member_user.phone_number = "+601#{rand(2..9)}#{rand(1000000..9999999)}"
        member_user.role = :member
        member_user.save!
        RestaurantUser.find_or_create_by!(restaurant: restaurant, user: member_user) do |ru|
          ru.role = :member
        end
      end
    end

    puts "Seed completed successfully!"
    puts "Created: 10 Restaurants, 10 Owners (Organizers), 10 Admins, and ~25 Members."
    puts "ALL PASSWORDS ARE: 12345678"
  end
end
