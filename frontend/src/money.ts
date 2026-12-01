// Formats a 4-decimal money string for display using the currency exponent.
// Rounding is half away from zero and does not use a binary float.
export function formatMoney(amount: string, exponent: number): string {
  const negative = amount.trim().startsWith("-")
  const [wholePart, fractionPart = ""] = amount.trim().replace(/^-/, "").split(".")
  const digits = (fractionPart + "0000").slice(0, 4)
  const scale = Math.max(0, exponent)
  let whole = wholePart.replace(/^0+(?=\d)/, "") || "0"
  let fraction = digits.slice(0, scale)
  const roundUp = Number(digits[scale] ?? "0") >= 5

  if (roundUp) {
    const padded = (whole + fraction.padEnd(scale, "0")).replace(/^0+(?=\d)/, "") || "0"
    const bumped = (BigInt(padded) + 1n).toString()
    if (scale === 0) {
      whole = bumped
      fraction = ""
    } else {
      const filled = bumped.padStart(scale + 1, "0")
      whole = filled.slice(0, -scale).replace(/^0+(?=\d)/, "") || "0"
      fraction = filled.slice(-scale)
    }
  } else if (scale > 0) {
    fraction = fraction.padEnd(scale, "0")
  }

  const sign = negative && !(whole === "0" && /^0*$/.test(fraction)) ? "-" : ""
  return scale === 0 ? `${sign}${whole}` : `${sign}${whole}.${fraction}`
}
