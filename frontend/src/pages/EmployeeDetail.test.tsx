import { render, screen } from "@testing-library/react"
import { AuditTable } from "./EmployeeDetail"

describe("AuditTable", () => {
  it("shows who changed what, with department names instead of ids", () => {
    render(
      <AuditTable
        departments={[{ id: 1, name: "Engineering" }, { id: 2, name: "Finance" }]}
        designations={[]}
        logs={[
          {
            id: 9,
            action: "employee.updated",
            actor: { id: 1, name: "Hana HR" },
            changeset: { department_id: [1, 2], status: ["active", "on_leave"] },
            created_at: "2026-12-01T10:00:00Z"
          },
          {
            id: 8,
            action: "compensation.revised",
            actor: { id: 1, name: "Hana HR" },
            changeset: { annual_amount: [null, "12000.0000"] },
            created_at: "2026-11-01T10:00:00Z"
          }
        ]}
      />
    )

    expect(screen.getByText("department: Engineering → Finance")).toBeInTheDocument()
    expect(screen.getByText("status: active → on_leave")).toBeInTheDocument()
    expect(screen.getByText("annual amount: 12000.0000")).toBeInTheDocument()
    expect(screen.getAllByRole("cell", { name: "Hana HR" })).toHaveLength(2)
    expect(screen.getByRole("cell", { name: "Revised pay" })).toBeInTheDocument()
  })
})
