import { render, screen } from "@testing-library/react"
import { MemoryRouter } from "react-router-dom"
import { Employee } from "../api"
import { EmployeeTable } from "./Employees"

const employee: Employee = {
  id: 1,
  employee_code: "ACME-1",
  first_name: "Ada",
  last_name: "Lovelace",
  email: "ada@acme.test",
  department: { id: 1, name: "Engineering" },
  designation: { id: 1, name: "Engineer" },
  country: { code: "IN", name: "India" },
  joined_on: "2022-04-01",
  status: "active",
  current_compensation: {
    id: 10,
    amount: "100000.5000",
    currency: "INR",
    pay_frequency: "monthly",
    weekly_hours: null,
    weeks_per_year: null,
    annual_amount: "1200006.0000",
    effective_on: "2024-01-01",
    superseded_on: null
  }
}

describe("EmployeeTable", () => {
  it("shows the contracted monthly amount and the annualized amount", () => {
    render(
      <MemoryRouter>
        <EmployeeTable employees={[employee]} currencies={[{ code: "INR", minor_unit_exponent: 2 }]} sort="name" onSort={() => undefined} />
      </MemoryRouter>
    )

    expect(screen.getByRole("cell", { name: "100000.50 INR" })).toBeInTheDocument()
    expect(screen.getByRole("cell", { name: "monthly" })).toBeInTheDocument()
    expect(screen.getByRole("cell", { name: "1200006.00 INR" })).toBeInTheDocument()
  })
})
