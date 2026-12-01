import { useEffect, useState } from "react"
import { Link } from "react-router-dom"
import { api, Currency, Employee } from "../api"
import { errorText } from "../App"
import { formatMoney } from "../money"
import { exponentFor, useReferenceData } from "../referenceData"

type Page = { data: Employee[]; meta: { page: number; per_page: number; total_count: number; total_pages: number } }
type Filters = { q: string; status: string; currency: string; department_id: string; designation_id: string; country: string }

const NO_FILTERS: Filters = { q: "", status: "", currency: "", department_id: "", designation_id: "", country: "" }

export function Employees() {
  const [page, setPage] = useState<Page | null>(null)
  const [filters, setFilters] = useState<Filters>(NO_FILTERS)
  const [sort, setSort] = useState("name")
  const [pageNumber, setPageNumber] = useState(1)
  const [message, setMessage] = useState<string | null>(null)
  const { departments, designations, countries, currencies } = useReferenceData()

  const filterQuery = new URLSearchParams(Object.entries(filters).filter(([, value]) => value !== ""))

  useEffect(() => {
    const params = new URLSearchParams(filterQuery)
    params.set("page", String(pageNumber))
    params.set("per_page", "25")
    params.set("sort", sort)
    api<Page>(`/api/v1/employees?${params}`)
      .then((payload) => {
        setPage(payload)
        setMessage(null)
      })
      .catch((error) => setMessage(errorText(error)))
  }, [filterQuery.toString(), sort, pageNumber])

  function setFilter(key: keyof Filters, value: string) {
    setPageNumber(1)
    setFilters((current) => ({ ...current, [key]: value }))
    if (key === "currency" && value === "" && sort.endsWith("annual_amount")) setSort("name")
  }

  function toggleSort(column: string) {
    setPageNumber(1)
    setSort((current) => (current === column ? `-${column}` : column))
  }

  return (
    <section>
      <div className="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
        <h1 className="h3 mb-0">Employees</h1>
        <div className="d-flex gap-2">
          <a className="btn btn-outline-secondary" href={`/api/v1/exports/employees.csv?${filterQuery}`}>Export CSV</a>
          <Link className="btn btn-outline-secondary" to="/employees/import">Import CSV</Link>
          <Link className="btn btn-primary" to="/employees/new">Add employee</Link>
        </div>
      </div>
      <div className="row g-3 align-items-end mb-3">
        <div className="col-md-4">
          <label className="form-label w-100">Search
            <input className="form-control" value={filters.q} onChange={(event) => setFilter("q", event.target.value)} />
          </label>
        </div>
        <div className="col-md-4">
          <label className="form-label w-100">Status
            <select className="form-select" value={filters.status} onChange={(event) => setFilter("status", event.target.value)}>
              <option value="">Any</option>
              <option value="active">Active</option>
              <option value="on_leave">On leave</option>
              <option value="terminated">Terminated</option>
            </select>
          </label>
        </div>
        <div className="col-md-4">
          <label className="form-label w-100">Country
            <select className="form-select" value={filters.country} onChange={(event) => setFilter("country", event.target.value)}>
              <option value="">Any</option>
              {countries.map((item) => <option key={item.code} value={item.code}>{item.name}</option>)}
            </select>
          </label>
        </div>
        <div className="col-md-3">
          <label className="form-label w-100">Department
            <select className="form-select" value={filters.department_id} onChange={(event) => setFilter("department_id", event.target.value)}>
              <option value="">Any</option>
              {departments.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
            </select>
          </label>
        </div>
        <div className="col-md-3">
          <label className="form-label w-100">Designation
            <select className="form-select" value={filters.designation_id} onChange={(event) => setFilter("designation_id", event.target.value)}>
              <option value="">Any</option>
              {designations.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
            </select>
          </label>
        </div>
        <div className="col-md-3">
          <label className="form-label w-100">Currency
            <select className="form-select" value={filters.currency} onChange={(event) => setFilter("currency", event.target.value)}>
              <option value="">Any</option>
              {currencies.map((item) => <option key={item.code} value={item.code}>{item.code}</option>)}
            </select>
          </label>
        </div>
        <div className="col-md-3">
          <label className="form-label w-100">Salary sort
            <select
              className="form-select"
              value={sort === "annual_amount" || sort === "-annual_amount" ? sort : ""}
              onChange={(event) => {
                if (!filters.currency) {
                  setMessage("Choose one currency before sorting by salary.")
                  return
                }
                setPageNumber(1)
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
  const exponent = (code: string) => exponentFor(currencies, code)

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

