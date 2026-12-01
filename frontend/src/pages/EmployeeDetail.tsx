import { FormEvent, useEffect, useState } from "react"
import { useParams } from "react-router-dom"
import { api, Compensation, Employee } from "../api"
import { errorText } from "../App"
import { formatMoney } from "../money"

export function EmployeeDetail() {
  const { id } = useParams()
  const [employee, setEmployee] = useState<Employee | null>(null)
  const [history, setHistory] = useState<Compensation[]>([])
  const [frequency, setFrequency] = useState("annual")
  const [message, setMessage] = useState<string | null>(null)
  const [exponents, setExponents] = useState<Record<string, number>>({})

  function load() {
    api<{ data: Employee }>(`/api/v1/employees/${id}`).then((payload) => setEmployee(payload.data))
    api<{ data: Compensation[] }>(`/api/v1/employees/${id}/compensations`).then((payload) => setHistory(payload.data))
  }

  useEffect(() => {
    load()
    api<{ data: { code: string; minor_unit_exponent: number }[] }>("/api/v1/currencies")
      .then((payload) => setExponents(Object.fromEntries(payload.data.map((item) => [item.code, item.minor_unit_exponent]))))
  }, [id])

  async function revise(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const form = new FormData(event.currentTarget)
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
      event.currentTarget.reset()
      load()
    } catch (error) {
      setMessage(errorText(error))
    }
  }

  if (!employee) return <p>Loading…</p>
  const exponent = (code: string) => exponents[code] ?? 2

  return (
    <section>
      <h1 className="h3">{employee.first_name} {employee.last_name}</h1>
      <p className="mb-1">{employee.employee_code} · {employee.email}</p>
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
          <label className="form-label">Amount
            <input className="form-control" name="amount" inputMode="decimal" required />
          </label>
        </div>
        <div className="col-sm-6 col-md-2">
          <label className="form-label">Currency
            <input className="form-control" name="currency" maxLength={3} required />
          </label>
        </div>
        <div className="col-sm-6 col-md-2">
          <label className="form-label">Pay frequency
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
              <label className="form-label">Weekly hours
                <input className="form-control" name="weekly_hours" defaultValue="40" required />
              </label>
            </div>
            <div className="col-sm-6 col-md-2">
              <label className="form-label">Weeks per year
                <input className="form-control" name="weeks_per_year" defaultValue="52" required />
              </label>
            </div>
          </>
        )}
        <div className="col-sm-6 col-md-2">
          <label className="form-label">Effective on
            <input className="form-control" name="effective_on" type="date" required />
          </label>
        </div>
        <div className="col-auto">
          <button className="btn btn-primary" type="submit">Revise pay</button>
        </div>
        {message && <p className="alert alert-danger mb-0">{message}</p>}
      </form>
    </section>
  )
}
