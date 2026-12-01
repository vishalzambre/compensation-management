import { formatMoney } from "./money"

describe("formatMoney", () => {
  it("keeps US dollars at two decimal places", () => {
    expect(formatMoney("180000.0000", 2)).toBe("180000.00")
  })

  it("shows yen with no decimal places", () => {
    expect(formatMoney("5000000.0000", 0)).toBe("5000000")
  })

  it("rounds half away from zero", () => {
    expect(formatMoney("14400.0720", 2)).toBe("14400.07")
    expect(formatMoney("1.0050", 2)).toBe("1.01")
  })
})
