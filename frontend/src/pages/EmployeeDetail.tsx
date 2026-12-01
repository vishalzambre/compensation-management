import { FormEvent, useEffect, useState } from "react"
import { Link, useParams } from "react-router-dom"
import { api, AuditLog, Compensation, Employee, Option } from "../api"
import { errorText } from "../App"
import { formatMoney } from "../money"
import { exponentFor, useReferenceData } from "../referenceData"

export function EmployeeDetail() {
  const { id } = useParams()
  const [employee, setEmployee] = useState<Employee | null>(null)
  const [history, setHistory] = useState<Compensation[]>([])
  const [audit, setAudit] = useState<AuditLog[]>([])
  const [frequency, setFrequency] = useState("annual")
  const [currency, setCurrency] = useState("")
  const [message, setMessage] = useState<string | null>(null)
  const { currencies, departments, designations } = useReferenceData()

  function load() {
    api<{ data: Employee }>(`/api/v1/employees/${id}`).then((payload) => {
      setEmployee(payload.data)
      setCurrency(payload.data.current_compensation?.currency ?? "")
    })
    api<{ data: Compensation[] }>(`/api/v1/employees/${id}/compensations`).then((payload) => setHistory(payload.data))
    api<{ data: AuditLog[] }>(`/api/v1/audit_logs?employee_id=${id}&per_page=50`).then((payload) => setAudit(payload.data))
  }

  useEffect(() => {
    load()
  }, [id])

  async function revise(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const formElement = event.currentTarget
    const form = new FormData(formElement)
    const payFrequency = String(form.get("pay_frequency"))
    try {
      await api(`/api/v1/employees/${id}/compensations`, {
        method: "POST",
        body: JSON.stringify({
          amount: form.get("amount"),
          currency: form.get("currency"),
          pay_frequency: payFrequency,
          weekly_hours: payFrequency === "hourly" ? form.get("weekly_hours") : null,
          weeks_per_year: payFrequency === "hourly" ? form.get("weeks_per_year") : null,
          effective_on: form.get("effective_on")
        })
      })
      setMessage(null)
      formElement.reset()
      setFrequency("annual")
      load()
    } catch (error) {
      setMessage(errorText(error))
    }
  }

  if (!employee) return <p>Loading…</p>
  const exponent = (code: string) => exponentFor(currencies, code)

  return (
    <section>
      <div className="d-flex flex-wrap justify-content-between align-items-center gap-2">
        <h1 className="h3 mb-0">{employee.first_name} {employee.last_name}</h1>
        <Link className="btn btn-outline-secondary" to={`/employees/${id}/edit`}>Edit person</Link>
      </div>
      <p className="mb-1 mt-2">{employee.employee_code} · {employee.email}</p>
      <p className="mb-1">{employee.department.name}, {employee.designation.name}, {employee.country.name}</p>
      <p className="text-body-secondary">Joined {employee.joined_on} · {employee.status}</p>
      <h2 className="h5">Compensation history</h2>
      <div className="table-responsive">
      <table className="table table-striped">
        <thead>
          <tr>
            <th>Effective</th>
            <th>Superseded</th>
            <th>Contracted</th>
            <th>Frequency</th>
            <th>Hours</th>
            <th>Annualized base pay</th>
          </tr>
        </thead>
        <tbody>
          {history.map((record) => (
            <tr key={record.id}>
              <td>{record.effective_on}</td>
              <td>{record.superseded_on ?? "—"}</td>
              <td>{formatMoney(record.amount, exponent(record.currency))} {record.currency}</td>
              <td>{record.pay_frequency}</td>
              <td>{record.weekly_hours ? `${record.weekly_hours} h/week` : "—"}</td>
              <td>{formatMoney(record.annual_amount, exponent(record.currency))} {record.currency}</td>
            </tr>
          ))}
        </tbody>
      </table>
      </div>
      <form className="row g-3 align-items-end" onSubmit={revise}>
        <h2 className="h5 mb-0">New revision</h2>
        <div className="col-sm-6 col-md-2">
          <label className="form-label w-100 mb-0">Amount
            <input className="form-control" name="amount" inputMode="decimal" required />
          </label>
        </div>
        <div className="col-sm-6 col-md-2">
          <label className="form-label w-100 mb-0">Currency
            <select className="form-select" name="currency" value={currency} onChange={(event) => setCurrency(event.target.value)} required>
              <option value="">Choose…</option>
              {currencies.map((item) => <option key={item.code} value={item.code}>{item.code}</option>)}
            </select>
          </label>
        </div>
        <div className="col-sm-6 col-md-2">
          <label className="form-label w-100 mb-0">Pay frequency
            <select className="form-select" name="pay_frequency" value={frequency} onChange={(event) => setFrequency(event.target.value)}>
              <option value="annual">Annual</option>
              <option value="monthly">Monthly</option>
              <option value="hourly">Hourly</option>
            </select>
          </label>
        </div>
        {frequency === "hourly" && (
          <>
            <div className="col-sm-6 col-md-2">
              <label className="form-label w-100 mb-0">Weekly hours
                <input className="form-control" name="weekly_hours" defaultValue="40" required />
              </label>
            </div>
            <div className="col-sm-6 col-md-2">
              <label className="form-label w-100 mb-0">Weeks per year
                <input className="form-control" name="weeks_per_year" defaultValue="52" required />
              </label>
            </div>
          </>
        )}
        <div className="col-sm-6 col-md-2">
          <label className="form-label w-100 mb-0">Effective on
            <input className="form-control" name="effective_on" type="date" required />
          </label>
        </div>
        <div className="col-auto">
          <button className="btn btn-primary" type="submit">Revise pay</button>
        </div>
        {message && <p className="alert alert-danger mb-0">{message}</p>}
      </form>
      <h2 className="h5 mt-4">Change history</h2>
      <AuditTable logs={audit} departments={departments} designations={designations} />
    </section>
  )
}

const ACTIONS: Record<string, string> = {
  "employee.created": "Created",
  "employee.updated": "Updated person",
  "compensation.revised": "Revised pay",
  "compensation.corrected": "Corrected pay"
}

export function AuditTable({ logs, departments, designations }: { logs: AuditLog[]; departments: Option[]; designations: Option[] }) {
  if (logs.length === 0) return <p className="text-body-secondary">No recorded changes.</p>

  const names: Record<string, Option[]> = { department_id: departments, designation_id: designations }
  const show = (field: string, value: unknown) => {
    if (value === null || value === undefined || value === "") return "—"
    return names[field]?.find((item) => item.id === value)?.name ?? String(value)
  }

  return (
    <div className="table-responsive">
      <table className="table table-sm table-striped">
        <thead><tr><th>When (UTC)</th><th>By</th><th>Action</th><th>Changes</th></tr></thead>
        <tbody>
          {logs.map((log) => (
            <tr key={log.id}>
              <td className="text-nowrap">{log.created_at.replace("T", " ").replace("Z", "")}</td>
              <td>{log.actor?.name ?? "System"}</td>
              <td>{ACTIONS[log.action] ?? log.action}</td>
              <td>
                <ul className="list-unstyled mb-0">
                  {Object.entries(log.changeset).map(([field, [before, after]]) => (
                    <li key={field}>
                      {field.replace(/_id$/, "").replaceAll("_", " ")}: {before === null ? show(field, after) : `${show(field, before)} → ${show(field, after)}`}
                    </li>
                  ))}
                </ul>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}
