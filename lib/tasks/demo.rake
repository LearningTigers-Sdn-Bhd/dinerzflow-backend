# frozen_string_literal: true

namespace :demo do
  desc "Add 3 demo restaurants with two weeks of data, each with its own team (local only)"
  task seed: :environment do
    abort "demo:seed only runs in development or test." unless Rails.env.local?

    require "active_support/testing/time_helpers"
    require "prawn"
    DemoSeed.include(ActiveSupport::Testing::TimeHelpers)
    DemoSeed.new.call
  end

  desc "Add the demo pictures to demo dishes that have none (local only)"
  task images: :environment do
    abort "demo:images only runs in development or test." unless Rails.env.local?

    puts "Added #{DemoSeed.add_images} pictures."
  end
end

# Sales, stock and loyalty go through the app's own services, so reports and balances add up.
class DemoSeed
  PASSWORD = "12345678"
  DAYS = 14

  SIZE = { "name" => "Size", "min" => 1, "max" => 1, "options" => [
    { "name" => "Regular", "price" => 0 }, { "name" => "Large", "price" => 2 }
  ] }.freeze
  SPICE = { "name" => "Spice level", "min" => 1, "max" => 1, "options" => [
    { "name" => "Mild", "price" => 0 }, { "name" => "Medium", "price" => 0 }, { "name" => "Extra hot", "price" => 0 }
  ] }.freeze
  EXTRAS = { "name" => "Add-ons", "min" => 0, "max" => 2, "options" => [
    { "name" => "Fried egg", "price" => 2 }, { "name" => "Extra cheese", "price" => 3.5 }
  ] }.freeze

  # Ingredient: name => [unit, cost]. Dish: [name, price, { ingredient => quantity }, modifier groups].
  RESTAURANTS = [
    {
      name: "Kopitiam Warisan", team: %w[test1 test2 test3],
      description: "Heritage Malaysian kopitiam serving nasi lemak, noodles and kopi.",
      pos: { service_charge_rate: 0, tax_rate: 6, cash_rounding: true, qr_ordering: true, qr_auto_accept: true },
      ingredients: { "Rice" => [ "g", 0.005 ], "Chicken" => [ "g", 0.016 ], "Noodles" => [ "g", 0.008 ],
                     "Coconut milk" => [ "ml", 0.012 ], "Coffee powder" => [ "g", 0.05 ], "Eggs" => [ "pcs", 0.5 ] },
      menu: {
        "Rice" => [
          [ "Nasi Lemak Ayam", 14.9, { "Rice" => 200, "Chicken" => 180, "Coconut milk" => 50, "Eggs" => 1 }, [ SPICE, EXTRAS ] ],
          [ "Chicken Rice", 12.5, { "Rice" => 200, "Chicken" => 160 }, [ EXTRAS ] ],
          [ "Nasi Goreng Kampung", 13.9, { "Rice" => 220, "Eggs" => 1 }, [ SPICE, EXTRAS ] ]
        ],
        "Noodles" => [
          [ "Curry Laksa", 15.9, { "Noodles" => 180, "Coconut milk" => 150, "Chicken" => 60 }, [ SPICE ] ],
          [ "Char Kuey Teow", 13.5, { "Noodles" => 200, "Eggs" => 1 }, [ SPICE ] ]
        ],
        "Drinks" => [
          [ "Kopi O", 3.5, { "Coffee powder" => 15 }, [ SIZE ] ],
          [ "Teh Tarik", 4.2, {}, [ SIZE ] ],
          [ "Sirap Bandung", 4.5, {}, [ SIZE ] ]
        ]
      }
    },
    {
      name: "Bella Trattoria", team: %w[owner.bella manager.bella cashier.bella],
      description: "Neighbourhood Italian with wood-fired pizza and fresh pasta.",
      pos: { service_charge_rate: 10, tax_rate: 6, cash_rounding: true, qr_ordering: true, qr_auto_accept: false },
      ingredients: { "Pizza dough" => [ "g", 0.008 ], "Mozzarella" => [ "g", 0.045 ], "Pasta" => [ "g", 0.012 ],
                     "Tomato sauce" => [ "ml", 0.01 ], "Beef" => [ "g", 0.055 ], "Mascarpone" => [ "g", 0.05 ] },
      menu: {
        "Pizza" => [
          [ "Margherita", 32, { "Pizza dough" => 250, "Mozzarella" => 120, "Tomato sauce" => 80 }, [ EXTRAS ] ],
          [ "Quattro Formaggi", 39, { "Pizza dough" => 250, "Mozzarella" => 200 }, [ EXTRAS ] ]
        ],
        "Pasta" => [
          [ "Beef Bolognese", 34, { "Pasta" => 130, "Beef" => 120, "Tomato sauce" => 100 }, [ EXTRAS ] ],
          [ "Penne Arrabbiata", 28, { "Pasta" => 130, "Tomato sauce" => 120 }, [ SPICE, EXTRAS ] ]
        ],
        "Mains" => [ [ "Bistecca", 89, { "Beef" => 300 }, [] ] ],
        "Desserts & Drinks" => [
          [ "Tiramisu", 22, { "Mascarpone" => 80 }, [] ],
          [ "Lemonade", 12, {}, [ SIZE ] ],
          [ "Espresso", 9, {}, [] ]
        ]
      }
    },
    {
      name: "Brew & Bloom Cafe", team: %w[owner.brew manager.brew cashier.brew],
      description: "Specialty coffee, all-day brunch and fresh bakes.",
      pos: { service_charge_rate: 5, tax_rate: 6, cash_rounding: true, qr_ordering: true, qr_auto_accept: false },
      ingredients: { "Coffee beans" => [ "g", 0.09 ], "Milk" => [ "ml", 0.008 ], "Sourdough" => [ "slice", 1.2 ],
                     "Avocado" => [ "pcs", 3.5 ], "Eggs" => [ "pcs", 0.5 ], "Croissant" => [ "pcs", 3 ] },
      menu: {
        "Coffee" => [
          [ "Flat White", 13, { "Coffee beans" => 18, "Milk" => 150 }, [ SIZE ] ],
          [ "Iced Latte", 14, { "Coffee beans" => 18, "Milk" => 180 }, [ SIZE ] ],
          [ "Long Black", 11, { "Coffee beans" => 18 }, [ SIZE ] ]
        ],
        "Brunch" => [
          [ "Avocado Toast", 26, { "Sourdough" => 2, "Avocado" => 1 }, [ EXTRAS ] ],
          [ "Eggs Benedict", 29, { "Sourdough" => 2, "Eggs" => 2 }, [ EXTRAS ] ]
        ],
        "Bakery" => [
          [ "Butter Croissant", 9.5, { "Croissant" => 1 }, [] ],
          [ "Ham & Cheese Croissant", 16, { "Croissant" => 1 }, [ EXTRAS ] ],
          [ "Banana Bread", 12, {}, [] ]
        ]
      }
    }
  ].freeze

  CUSTOMERS = [
    "Aisyah Rahman", "Lee Wei Kiat", "Kavitha Krishnan", "Daniel Wong", "Nurul Izzah", "Tan Mei Ling", "Suresh Naidu",
    "Clarice Lim", "Hafiz Osman", "Chong Kah Weng", "Priya Menon", "Joshua Liew", "Siti Aminah", "Marcus Teo", "Farah Idris"
  ].freeze

  REVIEWS = [
    [ 5, "Food came out fast and everything tasted great." ], [ 4, "Lovely place, a bit busy on weekends." ],
    [ 5, "Best in the area. Will come again!" ], [ 3, "Good food but we waited 30 minutes." ],
    [ 4, "Friendly staff and fair prices." ], [ 2, "My order was wrong the first time." ],
    [ 5, "Our family favourite." ], [ 4, "Great drinks, comfortable seats." ]
  ].freeze

  IMAGES = Rails.root.join("lib/tasks/demo_images")

  def self.owners
    User.where(email: RESTAURANTS.map { |spec| "#{spec[:team].first}@example.com" })
  end

  def self.add_images
    items = PosItem.where(restaurant_id: RestaurantUser.where(user: owners).select(:restaurant_id))
    items.where.missing(:image_attachment).count { |item| add_image(item) }
  end

  # Drawn for this project, one per dish, named after it.
  def self.add_image(item)
    file = IMAGES.join("#{item.name.parameterize}.webp")
    return false unless file.exist?

    item.update!(image: { io: file.open, filename: file.basename.to_s, content_type: "image/webp", identify: false })
  end

  def call
    owners = self.class.owners
    abort "The demo restaurants already exist. Nothing was changed." if RestaurantUser.exists?(user: owners)

    @rng = Random.new(42)
    @now = Time.current

    created = []
    begin
      RESTAURANTS.each_with_index do |spec, index|
        created << at(45.days.ago) { create_restaurant(spec) }
        fill(created.last, spec, index)
        puts "Seeded #{spec[:name]}: #{spec[:team].map { |login| "#{login}@example.com" }.join(", ")} (owner, manager, cashier)"
      end
    rescue StandardError
      # Not one big transaction: sign-up points are given after commit, and must carry the past date.
      created.each { |restaurant| Restaurant.find(restaurant.id).destroy! }
      raise
    end
    puts "Password for all: #{PASSWORD}"
  end

  private

  def at(time, &)
    travel_to(time, &)
  end

  def pick(list)
    list.sample(random: @rng)
  end

  def user(login, name)
    email = "#{login}@example.com"
    User.find_by(email: email) || User.create!(email: email, name: name, password: PASSWORD, role: :member)
  end

  def create_restaurant(spec)
    Restaurant.create!(name: spec[:name], description: spec[:description], payment_status: true)
  end

  def fill(restaurant, spec, index)
    @restaurant = restaurant
    at(45.days.ago) do
      setup_team_and_features(spec)
      setup_tables
      setup_menu(spec)
      setup_recommendations(spec)
    end
    setup_customers(index)
    setup_vouchers(spec)
    setup_reservations
    setup_reviews
    DAYS.downto(1) { |days_ago| past_day(@now.to_date - days_ago, days_ago) }
    waste_and_count
    today
  end

  def setup_team_and_features(spec)
    brand = spec[:name].split.first
    @owner, @manager, @cashier = spec[:team].zip(%w[Owner Manager Cashier]).map { |login, role| user(login, "#{brand} #{role}") }
    { @owner => :owner, @manager => :admin, @cashier => :member }.each do |user, role|
      @restaurant.restaurant_users.create!(user: user, role: role)
    end
    @restaurant.restaurant_features.create!(feature: :native_pos, config: spec[:pos])
    @restaurant.restaurant_features.create!(feature: :surprise_mechanics)
    @restaurant.restaurant_features.create!(feature: :table_reservation, config: {
      open_hour: "08:00", close_hour: "23:00", period: { breakfast: 45, lunch: 60, dinner: 90 },
      shift_boundaries: { breakfast_end_hour: "11:00", lunch_start_hour: "11:00", lunch_end_hour: "17:00",
                          dinner_start_hour: "17:00", dinner_end_hour: "23:00" }
    })
  end

  def setup_tables
    @tables = { "Main Hall" => [ "A", 8 ], "Terrace" => [ "T", 4 ] }.flat_map do |name, (prefix, count)|
      section = @restaurant.sections.create!(name: name)
      Array.new(count) do |i|
        shape, capacity = [ [ :small, 2 ], [ :circle, 4 ], [ :long, 6 ], [ :small, 4 ] ][i % 4]
        section.tables.create!(table_number: "#{prefix}#{i + 1}", capacity: capacity, shape: shape,
                               pos_x: 100 + (i % 4) * 160, pos_y: 100 + (i / 4) * 160)
      end
    end
  end

  def setup_menu(spec)
    @ingredients = spec[:ingredients].to_h do |name, (unit, cost)|
      ingredient = @restaurant.pos_ingredients.create!(
        name: name, unit: unit, unit_cost: cost, low_stock_threshold: bulk?(unit) ? 5_000 : 20
      )
      [ name, ingredient ]
    end
    @items = spec[:menu].each_with_index.flat_map do |(category_name, dishes), position|
      category = @restaurant.pos_categories.create!(name: category_name, position: position)
      dishes.map do |name, price, recipe, groups|
        item = @restaurant.pos_items.create!(name: name, price: price, pos_category: category, modifier_groups: groups)
        item.replace_recipe!(recipe.map { |key, quantity| { "ingredient_id" => @ingredients[key].id, "quantity" => quantity } })
        self.class.add_image(item)
        item
      end
    end
  end

  def bulk?(unit)
    unit.in?(%w[g ml])
  end

  def setup_recommendations(spec)
    { "Full Menu" => spec[:menu].values.flatten(1), "Chef's Picks" => spec[:menu].values.map(&:first) }.each do |name, dishes|
      recommendation = @restaurant.restaurant_recommendations.create!(
        name: name, media_type: :pdf, message: "#{name} from #{spec[:name]}. Ask our staff for today's specials."
      )
      pdf = Prawn::Document.new
      pdf.text spec[:name], size: 26, style: :bold
      pdf.text name, size: 16
      pdf.move_down 20
      dishes.each { |dish, price| pdf.text "#{dish}  -  RM #{format("%.2f", price)}", size: 13 }
      recommendation.document.attach(io: StringIO.new(pdf.render), filename: "#{name.parameterize}.pdf", content_type: "application/pdf")
    end
  end

  def setup_customers(index)
    labels = at(45.days.ago) { [ "Dietary preference", "Membership level" ].map { |label| @restaurant.custom_labels.create!(label: label) } }
    @customers = CUSTOMERS.each_with_index.map do |name, i|
      at((40 - i * 1.5).days.ago) do
        age = 22 + (i * 7) % 40
        customer = @restaurant.customers.create!(
          name: name, email: "#{name.parameterize(separator: ".")}@example.com", phone: format("+6010%d%06d", index, i + 1),
          gender: %w[female male][i % 2], age: age, birth_date: Date.current - age.years - (i * 11).days
        )
        customer.customer_labels.create!(custom_label: labels[0], value: pick([ "Halal", "Vegetarian", "No beef", "No nuts" ]))
        customer.customer_labels.create!(custom_label: labels[1], value: pick(%w[Bronze Silver Gold]))
        customer
      end
    end
  end

  def setup_vouchers(spec)
    vouchers = at(18.days.ago) do
      common = { valid_from: Time.current, valid_until: 3.months.from_now, is_public: true }
      list = [
        { name: "10% Off", code: "SAVE10", voucher_type: :percentage, value: 10, max_redemption: 5, description: "10% off the whole bill." },
        { name: "RM5 Off", code: "MINUS5", voucher_type: :fixed, value: 5, max_redemption: 3, description: "RM5 off any bill.",
          is_limited: true, count_limit: 100 },
        { name: "Free Dish", code: "FREEDISH", voucher_type: :free_items, max_redemption: 1, is_public: false,
          description: "One free dish, such as #{spec[:menu].values.first.first.first}." },
        { name: "Opening Week 20%", code: "OPEN20", voucher_type: :percentage, value: 20, valid_until: 5.days.from_now,
          description: "Opening promotion, now ended." }
      ]
      list.map { |attributes| @restaurant.vouchers.create!(common.merge(attributes)) }
    end

    @wallet = at(17.days.ago) do
      { "all" => [ vouchers[0..1], @customers ], "selective" => [ vouchers[2..3], @customers.first(6) ] }.flat_map do |scope, (sent, customers)|
        @restaurant.voucher_batches.create!(scope: scope, event_message: "Thank you for dining with us!", vouchers: sent, customers: customers)
        sent.product(customers).map do |voucher, customer|
          voucher.customer_vouchers.create!(customer: customer, code: SecureRandom.alphanumeric(8).upcase, distributed_at: Time.current)
        end
      end
    end
  end

  def setup_reservations
    (-DAYS..10).each do |offset|
      date = @now.to_date + offset
      [ [ 12, 30, 60 ], [ 19, 0, 90 ] ].each do |hour, minute, length|
        # The first tables are kept free for the live orders and the party seated now.
        @tables.drop(4).sample(2, random: @rng).each do |table|
          start = date.in_time_zone.change(hour: hour, min: minute)
          finish = start + length.minutes
          status = if finish <= @now then pick(%i[cleared cleared cleared cancelled])
          elsif start <= @now then :seated
          else pick(%i[confirmed confirmed pending])
          end
          reserve(table, start, finish, status)
        end
      end
    end
    reserve(@tables[3], @now - 20.minutes, @now + 70.minutes, :seated, "Birthday, please prepare a candle")
  end

  def reserve(table, start, finish, status, notes = pick([ nil, nil, "Window seat please", "High chair needed" ]))
    at([ start - 2.days, @now - 1.hour ].min) do
      Reservation.create!(customer: pick(@customers), tables: [ table ], start_time: start, end_time: finish, status: status,
                          party_size: @rng.rand(1..table.capacity), notes: notes)
    end
  end

  def setup_reviews
    service = Customers::OnboardingService.new(restaurant_id: @restaurant.public_id)
    REVIEWS.each_with_index do |(star, message), i|
      at((13 - i * 1.5).days.ago) do
        result = service.update_customer_review(customer_public_id: @customers[i].public_id, star: star, message: message)
        raise result[:message] unless result[:success]
      end
    end
  end

  def past_day(date, days_ago)
    morning = date.in_time_zone.change(hour: 9)
    receive_delivery(morning - 1.hour) if (days_ago % 7).zero?
    shift = at(morning) { open_shift }

    minutes = Array.new(date.on_weekend? ? 11 : 7) { @rng.rand(60..700) }.sort
    minutes.each_with_index { |minute, position| past_order(morning + minute.minutes, position, days_ago) }

    at(morning + 13.hours) do
      shift.pos_cash_movements.create!(user: @cashier, kind: :paid_out, amount: 25, reason: "Ice and cleaning supplies") if days_ago.even?
      expected = shift.cash_in_drawer
      difference = pick([ 0, 0, 0, -2, 1 ])
      shift.update!(expected_cash: expected, counted_cash: expected + difference, closed_by: @manager, closed_at: Time.current,
                    closing_note: difference.zero? ? nil : "Small change difference")
    end
  end

  def receive_delivery(time)
    at(time) do
      @ingredients.each_value do |ingredient|
        Pos::StockService.adjust(ingredient, kind: "purchase", quantity: bulk?(ingredient.unit) ? 40_000 : 400,
                                             unit_cost: ingredient.unit_cost, user: @manager, reason: "Weekly delivery")
      end
    end
  end

  def open_shift
    register = @restaurant.pos_registers.find_or_create_by!(name: PosRegister::DEFAULT_NAME)
    @restaurant.pos_shifts.create!(pos_register: register, opened_by: @cashier, opening_cash: 200)
  end

  # The second order of a day uses a voucher. The others show discounts, voids and refunds now and then.
  def past_order(time, position, days_ago)
    order = at(time) { start_order(takeaway: position % 4 == 3) }
    service = Pos::OrderService.new(order, user: @cashier, manager: true)
    at(time + 2.minutes) do
      service.fire
      if position == 4 && (days_ago % 3).zero?
        service.remove_line(order.pos_order_lines.first.id, reason: "Customer changed their mind", restock: true)
      end
    end

    if position == 5 && (days_ago % 5).zero?
      at(time + 10.minutes) { service.void(reason: "Customer left") }
      return
    end

    at(time + 35.minutes) do
      serve(order)
      redeem_voucher(service, order) if position == 1
      service.apply_discount(type: "percentage", value: 10, reason: "Regular customer") if position == 2 && days_ago.even?
      pay(service, order)
    end
    return unless position == 3 && (days_ago % 4).zero?

    at(time + 45.minutes) do
      payment = order.pos_payments.reload.first
      service.refund(payment_id: payment.id, amount: [ payment.amount, 10 ].min, reason: "Dish was cold", idempotency_key: SecureRandom.uuid)
    end
  end

  def start_order(takeaway: false, table: nil)
    order = Pos::OrderService.create(restaurant: @restaurant, user: @cashier, order_type: takeaway ? "takeaway" : "dine_in",
                                     table: takeaway ? nil : table || pick(@tables), guests: takeaway ? 1 : @rng.rand(1..4))
    service = Pos::OrderService.new(order, user: @cashier)
    @items.sample(@rng.rand(2..4), random: @rng).each do |item|
      service.add_line(item: item, quantity: @rng.rand(1..2), modifiers: choose(item))
    end
    order
  end

  def choose(item)
    item.modifier_groups.filter_map do |group|
      next if group["min"].zero? && @rng.rand < 0.7

      { "group" => group["name"], "option" => pick(group["options"])["name"] }
    end
  end

  def serve(order)
    order.pos_order_lines.reload.reject(&:voided?).each { |line| line.update!(status: :served) }
  end

  def redeem_voucher(service, order)
    mine = pick(@wallet.select { |candidate| candidate.can_redeem? && candidate.voucher.valid_until > Time.current })
    service.apply_voucher(mine.public_id, line_id: order.pos_order_lines.reload.reject(&:voided?).first.id)
  end

  def pay(service, order)
    method = pick(%w[cash cash card ewallet duitnow_qr])
    tip = method == "card" && @rng.rand < 0.4 ? 5 : nil
    service.pay(payment_method: method, amount: order.reload.balance, tip: tip, idempotency_key: SecureRandom.uuid,
                reference: method == "cash" ? nil : "DEMO#{@rng.rand(100_000..999_999)}")
  end

  # Leaves one ingredient low on stock and one dish sold out.
  def waste_and_count
    first, second = @ingredients.values
    at(@now - 2.hours) do
      Pos::StockService.adjust(first, kind: "waste", quantity: 500, reason: "Spoiled", user: @manager)
      Pos::StockService.adjust(second, kind: "stock_count", quantity: 4_500, reason: "Shelf count", user: @manager)
      @items.pop.update!(is_available: false)
    end
  end

  # An open till with paid bills, and one bill in each state of the order flow.
  def today
    at(@now - 90.minutes) { open_shift }
    4.times do |i|
      order = at(@now - (80 - i * 12).minutes) { start_order(takeaway: i.odd?) }
      at(@now - (70 - i * 12).minutes) do
        pay(Pos::OrderService.new(order, user: @cashier), order)
        serve(order)
      end
    end

    cooking = at(@now - 12.minutes) { start_order(table: @tables[0]).tap { |order| Pos::OrderService.new(order, user: @cashier).fire } }
    at(@now - 6.minutes) { start_order(takeaway: true).tap { |order| Pos::OrderService.new(order, user: @cashier).fire } }
    at(@now - 3.minutes) { cooking.pos_order_lines.reload.first.update!(status: :ready) }
    at(@now - 2.minutes) { start_order(table: @tables[1]) }
    at(@now - 1.minute) do
      lines = @items.first(2).map { |item| { "item_id" => item.id, "quantity" => 1, "modifiers" => choose(item) } }
      Pos::OrderService.create(restaurant: @restaurant, user: @cashier, order_type: "dine_in", table: @tables[2])
      Pos::GuestOrderService.new(@tables[2]).submit(lines: lines, batch: SecureRandom.uuid)
    end
  end
end
