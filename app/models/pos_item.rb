# frozen_string_literal: true

class PosItem < ApplicationRecord
  belongs_to :restaurant
  belongs_to :pos_category
  has_many :pos_recipe_lines, dependent: :destroy
  has_one_attached :image

  include PosLive

  # Languages of the QR menu besides the name itself: Malay and Chinese.
  LANGUAGES = %w[ms zh].freeze
  IMAGE_TYPES = %w[image/jpeg image/png image/webp].freeze
  IMAGE_LIMIT = 5.megabytes

  validates :name, presence: true
  validates :price, numericality: { greater_than_or_equal_to: 0, less_than: 1_000_000 }
  validate :category_belongs_to_restaurant
  validate :modifier_groups_are_well_formed
  validate :image_is_a_small_picture, if: -> { attachment_changes["image"].present? && image.attached? }

  # Resolves the diner's choice, e.g. [{ "group" => "Size", "option" => "Large" }], to priced modifiers.
  # Prices come from the menu, never from the client.
  def resolve_modifiers(selections)
    chosen = selections.map { |selection| [ selection["group"].to_s, selection["option"].to_s ] }
    raise Pos::Error, "The same option was chosen twice for #{name}." if chosen.uniq.size != chosen.size

    resolved = modifier_groups.flat_map do |group|
      picked = group["options"].select { |option| chosen.include?([ group["name"], option["name"] ]) }
      unless picked.size.between?(group["min"], group["max"])
        raise Pos::Error, "#{group["name"]}: choose #{[ group["min"], group["max"] ].uniq.join(" to ")} option(s)."
      end

      picked.map { |option| { "group" => group["name"], "option" => option["name"], "price" => option["price"] } }
    end
    raise Pos::Error, "#{name} has an option that is no longer on the menu." if resolved.size != chosen.size

    resolved
  end

  # Replaces the whole recipe. Rows are { ingredient_id, quantity, group, option }.
  def replace_recipe!(rows)
    transaction do
      pos_recipe_lines.destroy_all
      rows.each do |row|
        pos_recipe_lines.create!(
          pos_ingredient_id: row["ingredient_id"], quantity: row["quantity"],
          modifier_group: row["group"].presence, modifier_option: row["option"].presence
        )
      end
    end
  end

  private

  def image_is_a_small_picture
    errors.add(:image, "must be a JPG, PNG or WebP") unless IMAGE_TYPES.include?(image.blob.content_type)
    errors.add(:image, "must be smaller than 5 MB") if image.blob.byte_size > IMAGE_LIMIT
  end

  def category_belongs_to_restaurant
    return if pos_category.nil? || pos_category.restaurant_id == restaurant_id

    errors.add(:pos_category, "must belong to the same restaurant")
  end

  def modifier_groups_are_well_formed
    valid = modifier_groups.is_a?(Array) &&
      modifier_groups.all? { |group| valid_group?(group) } &&
      modifier_groups.map { |group| group["name"] }.uniq.size == modifier_groups.size

    errors.add(:modifier_groups, "need unique names, options with a price, and a min/max that fits the options") unless valid
  end

  def valid_group?(group)
    return false unless group.is_a?(Hash) && group["name"].present? && group["options"].is_a?(Array)

    options = group["options"]
    min, max = group.values_at("min", "max")
    options.all? { |option| valid_option?(option) } &&
      options.map { |option| option["name"] }.uniq.size == options.size &&
      min.is_a?(Integer) && max.is_a?(Integer) && min >= 0 && max >= 1 && min <= max && max <= options.size
  end

  def valid_option?(option)
    return false unless option.is_a?(Hash) && option["name"].present?

    price = BigDecimal(option["price"].to_s, exception: false)
    price.present? && price.finite? && price >= 0 && price < 1_000_000 && price == price.round(2)
  end
end
