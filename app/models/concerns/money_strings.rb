module MoneyStrings
  # Formats a decimal as a fixed 4-scale string so JSON never carries a float.
  #
  # @param value [Numeric, String, nil]
  # @return [String, nil]
  def money_string(value)
    return if value.nil?

    format("%.4f", BigDecimal(value.to_s))
  end
end
