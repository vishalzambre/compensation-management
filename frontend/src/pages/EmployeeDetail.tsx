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
      <h1>{employee.first_name} {employee.last_name}</h1>
      <p>{employee.employee_code} · {employee.email}</p>
      <p>{employee.department.name}, {employee.designation.name}, {employee.country.name}</p>
      <p>Joined {employee.joined_on} · {employee.status}</p>
      <h2>Compensation history</h2>
      <table>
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
      <form className="grid" onSubmit={revise}>
        <h2>New revision</h2>
        <input name="amount" placeholder="Amount" required />
        <input name="currency" placeholder="Currency" maxLength={3} required />
        <select name="pay_frequency" value={frequency} onChange={(event) => setFrequency(event.target.value)}>
          <option value="annual">Annual</option>
          <option value="monthly">Monthly</option>
          <option value="hourly">Hourly</option>
        </select>
        {frequency === "hourly" && (
          <>
            <input name="weekly_hours" placeholder="Weekly hours" defaultValue="40" required />
            <input name="weeks_per_year" placeholder="Weeks per year" defaultValue="52" required />
          </>
        )}
        <input name="effective_on" type="date" required />
        <button type="submit">Revise pay</button>
        {message && <p className="error">{message}</p>}
      </form>
    </section>
  )
}
