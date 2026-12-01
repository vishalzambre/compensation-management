class Currency < ApplicationRecord
  self.primary_key = "code"

  validates :code, :name, presence: true
  validates :minor_unit_exponent, inclusion: { in: [ 0, 2, 3 ] }
end
