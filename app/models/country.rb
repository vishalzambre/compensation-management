class Country < ApplicationRecord
  self.primary_key = "code"

  belongs_to :default_currency, class_name: "Currency", foreign_key: :default_currency_code, primary_key: :code

  validates :code, :name, presence: true
end
