# frozen_string_literal: true

module Slugify
  extend ActiveSupport::Concern

  class_methods do
    def slugify(source_column, target_column: :slug, uniqueness: true)
      before_validation do
        if send(source_column).present? && (send(target_column).blank? || send("#{source_column}_changed?"))
          base_slug = send(source_column).parameterize
          
          if uniqueness
            slug = base_slug
            count = 1
            while self.class.exists?(target_column => slug) && (new_record? || id != self.class.find_by(target_column => slug)&.id)
              slug = "#{base_slug}-#{count}"
              count += 1
            end
            send("#{target_column}=", slug)
          else
            send("#{target_column}=", base_slug)
          end
        end
      end
    end
  end
end
