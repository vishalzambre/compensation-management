import { FormEvent, useEffect, useState } from "react"
import { Link } from "react-router-dom"
import { api, Employee } from "../api"
import { errorText } from "../App"
import { formatMoney } from "../money"

type Page = { data: Employee[]; meta: { page: number; per_page: number; total_count: number; total_pages: number } }
type Option = { id: number; name: string }
type Currency = { code: string; minor_unit_exponent: number }

export function Employees() {
  const [page, setPage] = useState<Page | null>(null)
  const [query, setQuery] = useState("")
  const [status, setStatus] = useState("")
  const [currency, setCurrency] = useState("")
  const [sort, setSort] = useState("name")
  const [pageNumber, setPageNumber] = useState(1)
  const [refresh, setRefresh] = useState(0)
  const [message, setMessage] = useState<string | null>(null)
  const [currencies, setCurrencies] = useState<Currency[]>([])
  const [departments, setDepartments] = useState<Option[]>([])
  const [designations, setDesignations] = useState<Option[]>([])
  const [countries, setCountries] = useState<{ code: string; name: string }[]>([])

  useEffect(() => {
    api<{ data: Currency[] }>("/api/v1/currencies").then((payload) => setCurrencies(payload.data))
    api<{ data: Option[] }>("/api/v1/departments").then((payload) => setDepartments(payload.data))
    api<{ data: Option[] }>("/api/v1/designations").then((payload) => setDesignations(payload.data))
    api<{ data: { code: string; name: string }[] }>("/api/v1/countries").then((payload) => setCountries(payload.data))
  }, [])

  useEffect(() => {
    const params = new URLSearchParams({ page: String(pageNumber), per_page: "25", sort })
    if (query) params.set("q", query)
    if (status) params.set("status", status)
    if (currency) params.set("currency", currency)
    api<Page>(`/api/v1/employees?${params}`)
      .then((payload) => {
        setPage(payload)
        setMessage(null)
      })
      .catch((error) => setMessage(errorText(error)))
  }, [query, status, currency, sort, pageNumber, refresh])

  function toggleSort(column: string) {
    setPageNumber(1)
    setSort((current) => (current === column ? `-${column}` : column))
  }

  return (
    <section>
      <h1>Employees</h1>
      <div className="toolbar">
        <label>
          Search
          <input value={query} onChange={(event) => { setPageNumber(1); setQuery(event.target.value) }} />
        </label>
        <label>
          Status
          <select value={status} onChange={(event) => { setPageNumber(1); setStatus(event.target.value) }}>
            <option value="">Any</option>
            <option value="active">Active</option>
            <option value="on_leave">On leave</option>
            <option value="terminated">Terminated</option>
          </select>
        </label>
        <label>
          Currency
          <select value={currency} onChange={(event) => { setPageNumber(1); setCurrency(event.target.value) }}>
            <option value="">Any</option>
            {currencies.map((item) => <option key={item.code} value={item.code}>{item.code}</option>)}
          </select>
        </label>
        <label>
          Salary sort
          <select
            value={sort === "annual_amount" || sort === "-annual_amount" ? sort : ""}
            onChange={(event) => {
              if (!currency) {
                setMessage("Choose one currency before sorting by salary.")
                return
              }
              setSort(event.target.value || "name")
            }}
          >
            <option value="">Name</option>
            <option value="annual_amount">Annualized, low to high</option>
            <option value="-annual_amount">Annualized, high to low</option>
          </select>
        </label>
        <a href={`/api/v1/exports/employees.csv?${new URLSearchParams({ ...(query ? { q: query } : {}), ...(status ? { status } : {}), ...(currency ? { currency } : {}) })}`}>Export CSV</a>
      </div>
      {message && <p className="error">{message}</p>}
      <EmployeeTable employees={page?.data ?? []} currencies={currencies} sort={sort} onSort={toggleSort} />
      <div className="pager">
        <button type="button" disabled={pageNumber <= 1} onClick={() => setPageNumber((value) => value - 1)}>Previous</button>
        <span>Page {page?.meta.page ?? 1} of {page?.meta.total_pages ?? 0} ({page?.meta.total_count ?? 0})</span>
        <button type="button" disabled={!page || pageNumber >= page.meta.total_pages} onClick={() => setPageNumber((value) => value + 1)}>Next</button>
      </div>
      <CreateEmployee departments={departments} designations={designations} countries={countries} currencies={currencies} onCreated={() => { setPageNumber(1); setRefresh((value) => value + 1) }} />
    </section>
  )
}

export function EmployeeTable({
  employees,
  currencies,
  sort,
  onSort
}: {
  employees: Employee[]
  currencies: Currency[]
  sort: string
  onSort: (column: string) => void
}) {
  const exponent = (code: string) => currencies.find((item) => item.code === code)?.minor_unit_exponent ?? 2

  return (
    <table>
      <thead>
        <tr>
          <th>Code</th>
          <th><button type="button" onClick={() => onSort("name")}>Name{mark(sort, "name")}</button></th>
          <th>Email</th>
          <th><button type="button" onClick={() => onSort("department")}>Department{mark(sort, "department")}</button></th>
          <th><button type="button" onClick={() => onSort("country")}>Country{mark(sort, "country")}</button></th>
          <th>Status</th>
          <th>Contracted</th>
          <th>Frequency</th>
          <th>Annualized base pay</th>
        </tr>
      </thead>
      <tbody>
        {employees.map((employee) => {
          const pay = employee.current_compensation
          return (
            <tr key={employee.id}>
              <td><Link to={`/employees/${employee.id}`}>{employee.employee_code}</Link></td>
              <td>{employee.first_name} {employee.last_name}</td>
              <td>{employee.email}</td>
              <td>{employee.department.name}</td>
              <td>{employee.country.name}</td>
              <td>{employee.status}</td>
              <td>{pay ? `${formatMoney(pay.amount, exponent(pay.currency))} ${pay.currency}` : "—"}</td>
              <td>{pay?.pay_frequency ?? "—"}</td>
              <td>{pay ? `${formatMoney(pay.annual_amount, exponent(pay.currency))} ${pay.currency}` : "—"}</td>
            </tr>
          )
        })}
      </tbody>
    </table>
  )
}

function mark(sort: string, column: string) {
  if (sort === column) return " ↑"
  if (sort === `-${column}`) return " ↓"
  return ""
}

function CreateEmployee({
  departments,
  designations,
  countries,
  currencies,
  onCreated
}: {
  departments: Option[]
  designations: Option[]
  countries: { code: string; name: string }[]
  currencies: Currency[]
  onCreated: () => void
}) {
  const [message, setMessage] = useState<string | null>(null)

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const form = new FormData(event.currentTarget)
    const body: Record<string, unknown> = {
      employee_code: form.get("employee_code"),
      first_name: form.get("first_name"),
      last_name: form.get("last_name"),
      email: form.get("email"),
      department_id: Number(form.get("department_id")),
      designation_id: Number(form.get("designation_id")),
      country_code: form.get("country_code"),
      joined_on: form.get("joined_on"),
      status: form.get("status")
    }
    if (form.get("amount")) {
      body.compensation = {
        amount: form.get("amount"),
        currency: form.get("currency"),
        pay_frequency: form.get("pay_frequency"),
        weekly_hours: form.get("pay_frequency") === "hourly" ? form.get("weekly_hours") : null,
        weeks_per_year: form.get("pay_frequency") === "hourly" ? form.get("weeks_per_year") : null,
        effective_on: form.get("effective_on")
      }
    }
    try {
      await api("/api/v1/employees", { method: "POST", body: JSON.stringify(body) })
      event.currentTarget.reset()
      setMessage(null)
      onCreated()
    } catch (error) {
      setMessage(errorText(error))
    }
  }

  return (
    <form className="grid" onSubmit={submit}>
      <h2>Add employee</h2>
      <input name="employee_code" placeholder="Employee code" required />
      <input name="first_name" placeholder="First name" required />
      <input name="last_name" placeholder="Last name" required />
      <input name="email" type="email" placeholder="Email" required />
      <select name="department_id" required>{departments.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}</select>
      <select name="designation_id" required>{designations.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}</select>
      <select name="country_code" required>{countries.map((item) => <option key={item.code} value={item.code}>{item.name}</option>)}</select>
      <input name="joined_on" type="date" required />
      <select name="status" defaultValue="active"><option value="active">Active</option><option value="on_leave">On leave</option><option value="terminated">Terminated</option></select>
      <input name="amount" placeholder="Amount" />
      <select name="currency">{currencies.map((item) => <option key={item.code}>{item.code}</option>)}</select>
      <select name="pay_frequency" defaultValue="annual"><option value="annual">Annual</option><option value="monthly">Monthly</option><option value="hourly">Hourly</option></select>
      <input name="weekly_hours" placeholder="Weekly hours" defaultValue="40" />
      <input name="weeks_per_year" placeholder="Weeks per year" defaultValue="52" />
      <input name="effective_on" type="date" />
      <button type="submit">Save</button>
      {message && <p className="error">{message}</p>}
    </form>
  )
}

