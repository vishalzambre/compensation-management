import { fireEvent, render, screen, waitFor } from "@testing-library/react"
import { MemoryRouter, Route, Routes } from "react-router-dom"
import { NewEmployee } from "./NewEmployee"

const posts: unknown[] = []

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } })
}

beforeEach(() => {
  posts.length = 0
  vi.stubGlobal("fetch", vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
    const url = String(input)
    if (url.endsWith("/api/v1/departments")) return json({ data: [{ id: 1, name: "Engineering" }] })
    if (url.endsWith("/api/v1/designations")) return json({ data: [{ id: 2, name: "Engineer" }] })
    if (url.endsWith("/api/v1/countries")) return json({ data: [{ code: "IN", name: "India" }] })
    if (url.endsWith("/api/v1/currencies")) return json({ data: [{ code: "INR", minor_unit_exponent: 2 }] })
    if (url.endsWith("/api/v1/employees") && init?.method === "POST") {
      const body = JSON.parse(String(init.body))
      posts.push(body)
      if (body.email === "taken@acme.test") {
        return json({
          error: {
            code: "validation_failed",
            message: "Employee is invalid.",
            details: [{ field: "email", message: "has already been taken" }]
          }
        }, 422)
      }
      return json({ data: { id: 42 } }, 201)
    }
    return json({ error: { message: "not found" } }, 404)
  }))
})

afterEach(() => {
  vi.unstubAllGlobals()
})

function renderPage() {
  return render(
    <MemoryRouter initialEntries={["/employees/new"]}>
      <Routes>
        <Route path="/employees/new" element={<NewEmployee />} />
        <Route path="/employees/:id" element={<p>Saved employee</p>} />
      </Routes>
    </MemoryRouter>
  )
}

async function fillPerson(email = "ada@acme.test") {
  await screen.findByRole("option", { name: "Engineering" })
  fireEvent.change(screen.getByLabelText("Employee code"), { target: { value: "ACME-42" } })
  fireEvent.change(screen.getByLabelText("First name"), { target: { value: "Ada" } })
  fireEvent.change(screen.getByLabelText("Last name"), { target: { value: "Lovelace" } })
  fireEvent.change(screen.getByLabelText("Email"), { target: { value: email } })
  fireEvent.change(screen.getByLabelText("Department"), { target: { value: "1" } })
  fireEvent.change(screen.getByLabelText("Designation"), { target: { value: "2" } })
  fireEvent.change(screen.getByLabelText("Country"), { target: { value: "IN" } })
  fireEvent.change(screen.getByLabelText("Date joined"), { target: { value: "2024-01-15" } })
}

describe("NewEmployee", () => {
  it("shows field errors and does not save an empty form", async () => {
    renderPage()
    fireEvent.click(await screen.findByRole("button", { name: "Save employee" }))

    expect(screen.getByText("Enter an employee code.")).toBeInTheDocument()
    expect(screen.getByText("Enter a first name.")).toBeInTheDocument()
    expect(screen.queryByText("Enter a valid email address.")).not.toBeInTheDocument()
    expect(screen.getByText("Enter an email address.")).toBeInTheDocument()
    expect(screen.getByText("Choose a department.")).toBeInTheDocument()
    expect(screen.getByText("Choose a country.")).toBeInTheDocument()
    expect(screen.getByText("Enter the date joined.")).toBeInTheDocument()
    expect(posts).toHaveLength(0)
  })

  it("rejects an invalid email and a zero starting amount", async () => {
    renderPage()
    await fillPerson("ada")
    fireEvent.click(screen.getByLabelText("Add starting pay now"))
    fireEvent.change(screen.getByLabelText("Amount"), { target: { value: "0" } })
    fireEvent.change(screen.getByLabelText("Currency"), { target: { value: "INR" } })
    fireEvent.change(screen.getByLabelText("Effective on"), { target: { value: "2024-01-15" } })
    fireEvent.click(screen.getByRole("button", { name: "Save employee" }))

    expect(screen.getByText("Enter a valid email address.")).toBeInTheDocument()
    expect(screen.getByText("Enter an amount greater than zero, with at most 4 decimal places.")).toBeInTheDocument()
    expect(posts).toHaveLength(0)
  })

  it("requires hourly factors and omits them for a monthly salary", async () => {
    renderPage()
    await fillPerson()
    fireEvent.click(screen.getByLabelText("Add starting pay now"))
    fireEvent.change(screen.getByLabelText("Pay frequency"), { target: { value: "hourly" } })
    fireEvent.change(screen.getByLabelText("Weekly hours"), { target: { value: "0" } })
    fireEvent.click(screen.getByRole("button", { name: "Save employee" }))
    expect(screen.getByText("Enter weekly hours greater than 0 and at most 80.")).toBeInTheDocument()

    fireEvent.change(screen.getByLabelText("Pay frequency"), { target: { value: "monthly" } })
    fireEvent.change(screen.getByLabelText("Amount"), { target: { value: "100000.5000" } })
    fireEvent.change(screen.getByLabelText("Currency"), { target: { value: "INR" } })
    fireEvent.change(screen.getByLabelText("Effective on"), { target: { value: "2024-01-15" } })
    fireEvent.click(screen.getByRole("button", { name: "Save employee" }))

    await screen.findByText("Saved employee")
    expect(posts[0]).toMatchObject({
      employee_code: "ACME-42",
      email: "ada@acme.test",
      compensation: {
        amount: "100000.5000",
        currency: "INR",
        pay_frequency: "monthly",
        weekly_hours: null,
        weeks_per_year: null,
        effective_on: "2024-01-15"
      }
    })
  })

  it("saves a person without pay", async () => {
    renderPage()
    await fillPerson()
    fireEvent.click(screen.getByRole("button", { name: "Save employee" }))
    await screen.findByText("Saved employee")
    expect(posts[0]).not.toHaveProperty("compensation")
  })

  it("shows a duplicate email on that field", async () => {
    renderPage()
    await fillPerson("taken@acme.test")
    fireEvent.click(screen.getByRole("button", { name: "Save employee" }))

    expect(await screen.findByRole("alert")).toHaveTextContent("Employee is invalid.")
    expect(screen.getByText("has already been taken")).toBeInTheDocument()
    await waitFor(() => expect(posts).toHaveLength(1))
  })
})
