import { useEffect, useState } from "react"
import { Link } from "react-router-dom"
import { api, Employee } from "../api"
import { errorText } from "../App"
import { formatMoney } from "../money"

type Page = { data: Employee[]; meta: { page: number; per_page: number; total_count: number; total_pages: number } }
type Currency = { code: string; minor_unit_exponent: number }

export function Employees() {
  const [page, setPage] = useState<Page | null>(null)
  const [query, setQuery] = useState("")
  const [status, setStatus] = useState("")
  const [currency, setCurrency] = useState("")
  const [sort, setSort] = useState("name")
  const [pageNumber, setPageNumber] = useState(1)
  const [message, setMessage] = useState<string | null>(null)
  const [currencies, setCurrencies] = useState<Currency[]>([])

  useEffect(() => {
    api<{ data: Currency[] }>("/api/v1/currencies").then((payload) => setCurrencies(payload.data))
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
  }, [query, status, currency, sort, pageNumber])

  function toggleSort(column: string) {
    setPageNumber(1)
    setSort((current) => (current === column ? `-${column}` : column))
  }

  const exportQuery = new URLSearchParams({
    ...(query ? { q: query } : {}),
    ...(status ? { status } : {}),
    ...(currency ? { currency } : {})
  })

  return (
    <section>
      <div className="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
        <h1 className="h3 mb-0">Employees</h1>
        <div className="d-flex gap-2">
          <a className="btn btn-outline-secondary" href={`/api/v1/exports/employees.csv?${exportQuery}`}>Export CSV</a>
          <Link className="btn btn-primary" to="/employees/new">Add employee</Link>
        </div>
      </div>
      <div className="row g-3 align-items-end mb-3">
        <div className="col-md-3">
          <label className="form-label">Search
            <input className="form-control" value={query} onChange={(event) => { setPageNumber(1); setQuery(event.target.value) }} />
          </label>
        </div>
        <div className="col-md-3">
          <label className="form-label">Status
            <select className="form-select" value={status} onChange={(event) => { setPageNumber(1); setStatus(event.target.value) }}>
              <option value="">Any</option>
              <option value="active">Active</option>
              <option value="on_leave">On leave</option>
              <option value="terminated">Terminated</option>
            </select>
          </label>
        </div>
        <div className="col-md-3">
          <label className="form-label">Currency
            <select className="form-select" value={currency} onChange={(event) => { setPageNumber(1); setCurrency(event.target.value) }}>
              <option value="">Any</option>
              {currencies.map((item) => <option key={item.code} value={item.code}>{item.code}</option>)}
            </select>
          </label>
        </div>
        <div className="col-md-3">
          <label className="form-label">Salary sort
            <select
              className="form-select"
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
        </div>
      </div>
      {message && <p className="alert alert-danger">{message}</p>}
      <EmployeeTable employees={page?.data ?? []} currencies={currencies} sort={sort} onSort={toggleSort} />
      <nav className="d-flex align-items-center gap-3" aria-label="Pages">
        <button className="btn btn-outline-secondary" type="button" disabled={pageNumber <= 1} onClick={() => setPageNumber((value) => value - 1)}>Previous</button>
        <span>Page {page?.meta.page ?? 1} of {page?.meta.total_pages ?? 0} ({page?.meta.total_count ?? 0})</span>
        <button className="btn btn-outline-secondary" type="button" disabled={!page || pageNumber >= page.meta.total_pages} onClick={() => setPageNumber((value) => value + 1)}>Next</button>
      </nav>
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
    <div className="table-responsive">
      <table className="table table-striped table-hover align-middle">
        <thead>
          <tr>
            <th>Code</th>
            <th><button className="btn btn-link btn-sm p-0 fw-semibold text-decoration-none" type="button" onClick={() => onSort("name")}>Name{mark(sort, "name")}</button></th>
            <th>Email</th>
            <th><button className="btn btn-link btn-sm p-0 fw-semibold text-decoration-none" type="button" onClick={() => onSort("department")}>Department{mark(sort, "department")}</button></th>
            <th><button className="btn btn-link btn-sm p-0 fw-semibold text-decoration-none" type="button" onClick={() => onSort("country")}>Country{mark(sort, "country")}</button></th>
            <th>Status</th>
            <th className="text-end">Contracted</th>
            <th>Frequency</th>
            <th className="text-end">Annualized base pay</th>
          </tr>
        </thead>
        <tbody>
          {employees.map((employee) => {
            const pay = employee.current_compensation
            return (
              <tr key={employee.id}>
                <td className="text-nowrap"><Link to={`/employees/${employee.id}`}>{employee.employee_code}</Link></td>
                <td className="text-nowrap">{employee.first_name} {employee.last_name}</td>
                <td>{employee.email}</td>
                <td>{employee.department.name}</td>
                <td>{employee.country.name}</td>
                <td><span className={`badge ${statusBadge(employee.status)}`}>{statusLabel(employee.status)}</span></td>
                <td className="text-end text-nowrap">{pay ? `${formatMoney(pay.amount, exponent(pay.currency))} ${pay.currency}` : "—"}</td>
                <td>{pay?.pay_frequency ?? "—"}</td>
                <td className="text-end text-nowrap">{pay ? `${formatMoney(pay.annual_amount, exponent(pay.currency))} ${pay.currency}` : "—"}</td>
              </tr>
            )
          })}
        </tbody>
      </table>
    </div>
  )
}

function statusLabel(status: string) {
  if (status === "on_leave") return "On leave"
  if (status === "terminated") return "Terminated"
  return "Active"
}

function statusBadge(status: string) {
  if (status === "on_leave") return "text-bg-warning"
  if (status === "terminated") return "text-bg-secondary"
  return "text-bg-success"
}

function mark(sort: string, column: string) {
  if (sort === column) return " ↑"
  if (sort === `-${column}`) return " ↓"
  return ""
}

