# frozen_string_literal: true

class Image < ApplicationRecord
  belongs_to :imageable, polymorphic: true, touch: true

  validates :image_token, presence: true, uniqueness: true
end
