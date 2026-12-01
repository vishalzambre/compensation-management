import { render, screen } from "@testing-library/react"
import { Dashboard } from "../api"
import { ReportTables } from "./Report"

const report: Dashboard = {
  as_of: "2026-12-01",
  population: "employed",
  headcount: { active: 3, on_leave: 0, terminated: 0 },
  missing_compensation_count: 0,
  native_totals: [
    { currency: "INR", employee_count: 1, total_annual: "1200006.0000", average_annual: "1200006.0000", median_annual: "1200006.0000" },
    { currency: "USD", employee_count: 1, total_annual: "180000.0000", average_annual: "180000.0000", median_annual: "180000.0000" }
  ],
  reporting_total: {
    currency: "USD",
    total_annual: "194400.0720",
    average_annual: "97200.0360",
    included_count: 2,
    excluded_count: 0,
    rate_as_of: "2026-12-01",
    methodology: "Converted with stored rates."
  },
  by_country: [
    {
      key: "IN",
      label: "India",
      employee_count: 2,
      missing_compensation_count: 0,
      by_currency: [
        { currency: "INR", employee_count: 1, total_annual: "1200006.0000", average_annual: "1200006.0000", median_annual: "1200006.0000" },
        { currency: "USD", employee_count: 1, total_annual: "180000.0000", average_annual: "180000.0000", median_annual: "180000.0000" }
      ]
    }
  ],
  by_department: []
}

const currencies = [
  { code: "INR", minor_unit_exponent: 2 },
  { code: "JPY", minor_unit_exponent: 0 },
  { code: "USD", minor_unit_exponent: 2 }
]

describe("ReportTables", () => {
  it("lists each currency and does not add those totals together", () => {
    render(<ReportTables report={report} byDesignation={[]} currencies={currencies} />)

    expect(screen.getAllByRole("cell", { name: "INR" })).toHaveLength(2)
    expect(screen.getAllByRole("cell", { name: "USD" }).length).toBeGreaterThan(0)
    expect(screen.getByText("194400.07 USD")).toBeInTheDocument()
    expect(screen.queryByText(/1380006/)).not.toBeInTheDocument()
    expect(screen.getAllByRole("cell", { name: "India" })).toHaveLength(2)
  })

  it("formats money with each currency's minor units and lists designations", () => {
    const yen = { currency: "JPY", employee_count: 1, total_annual: "5000000.0000", average_annual: "5000000.0000", median_annual: "5000000.0000" }
    render(
      <ReportTables
        report={{ ...report, native_totals: [yen] }}
        byDesignation={[{ key: 7, label: "Engineer", employee_count: 1, missing_compensation_count: 0, by_currency: [yen] }]}
        currencies={currencies}
      />
    )

    expect(screen.getAllByRole("cell", { name: "5000000 JPY" }).length).toBeGreaterThan(0)
    expect(screen.getByRole("cell", { name: "Engineer" })).toBeInTheDocument()
  })
})
