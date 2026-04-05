# frozen_string_literal: true

# Reset database
puts "Destroying all users..."
User.destroy_all

puts "Seeding users..."

# Common password
password = "12345678"

# 1. Super Admin
User.create!(
  email: "s@s.com",
  password: password,
  password_confirmation: password,
  name: "Super Admin",
  role: :super_admin
)
puts "Created Super Admin: s@s.com"

# 2. Admins
[ "admin_1@dinerzflow.com", "admin_2@dinerzflow.com" ].each_with_index do |email, index|
  User.create!(
    email: email,
    password: password,
    password_confirmation: password,
    name: "Admin #{index + 1}",
    role: :admin
  )
  puts "Created Admin: #{email}"
end

# 3. Organizers
[ "fancyfood@example.com", "sweetbakery@example.com", "teapotdrink@example.com" ].each do |email|
  name = email.split('@').first.capitalize
  User.create!(
    email: email,
    password: password,
    password_confirmation: password,
    name: name,
    role: :organizer
  )
  puts "Created Organizer: #{email}"
end

puts "Database seeding completed successfully!"
