import { render, screen } from "@testing-library/react"
import { ImportSummary } from "./ImportEmployees"

describe("ImportSummary", () => {
  it("reports the counts and lists each failed row with its problems", () => {
    render(
      <ImportSummary
        result={{
          created: 3,
          updated: 1,
          failed: 2,
          errors: [
            { row: 2, messages: ["currency is not a known ISO code"] },
            { row: 5, messages: ["department is unknown", "status is invalid"] }
          ]
        }}
      />
    )

    expect(screen.getByRole("status")).toHaveTextContent("3 created, 1 updated, 2 failed.")
    expect(screen.getByRole("cell", { name: "currency is not a known ISO code" })).toBeInTheDocument()
    expect(screen.getByRole("cell", { name: "department is unknown; status is invalid" })).toBeInTheDocument()
  })

  it("says how many failures are hidden when the server truncated the list", () => {
    render(<ImportSummary result={{ created: 0, updated: 0, failed: 150, errors: [{ row: 1, messages: ["employee_code is missing"] }] }} />)

    expect(screen.getByText("Showing the first 1 of 150 failed rows.")).toBeInTheDocument()
  })
})
