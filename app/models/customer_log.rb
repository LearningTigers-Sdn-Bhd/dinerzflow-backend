# frozen_string_literal: true

class CustomerLog < ApplicationRecord
  self.ignored_columns = []

  belongs_to :customer

  validates :action_name, presence: true

  def readonly?
    !new_record?
  end
end
