class ExchangeRate < ApplicationRecord
  belongs_to :base_currency_record, class_name: "Currency", foreign_key: :base_currency, primary_key: :code
  belongs_to :quote_currency_record, class_name: "Currency", foreign_key: :quote_currency, primary_key: :code
  belongs_to :created_by, class_name: "User", optional: true

  validates :rate, numericality: { greater_than: 0 }
  validates :as_of, :source, presence: true
  validates :quote_currency, uniqueness: { scope: [ :base_currency, :as_of ] }

  # Latest stored rate on or before +as_of+ for one currency pair.
  #
  # @param base [String] reporting currency
  # @param quote [String] employee currency
  # @param as_of [Date]
  # @return [ExchangeRate, nil]
  def self.selected(base:, quote:, as_of:)
    where(base_currency: base, quote_currency: quote).where("as_of <= ?", as_of).order(as_of: :desc).first
  end
end
