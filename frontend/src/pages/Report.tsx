import { useEffect, useState } from "react"
import { api, CurrencyTotal, Dashboard, Group } from "../api"
import { errorText } from "../App"

export function Report() {
  const [asOf, setAsOf] = useState("")
  const [report, setReport] = useState<Dashboard | null>(null)
  const [message, setMessage] = useState<string | null>(null)

  useEffect(() => {
    const params = new URLSearchParams()
    if (asOf) params.set("as_of", asOf)
    api<{ data: Dashboard }>(`/api/v1/dashboard?${params}`)
      .then((payload) => {
        setReport(payload.data)
        setMessage(null)
      })
      .catch((error) => setMessage(errorText(error)))
  }, [asOf])

  return (
    <section>
      <h1>Annualized base pay</h1>
      <label>
        As of
        <input type="date" value={asOf} onChange={(event) => setAsOf(event.target.value)} />
      </label>
      {message && <p className="error">{message}</p>}
      {report && <ReportTables report={report} />}
    </section>
  )
}

export function ReportTables({ report }: { report: Dashboard }) {
  return (
    <>
      <h2>Headcount</h2>
      <table>
        <thead><tr><th>Active</th><th>On leave</th><th>Terminated</th><th>Missing pay</th></tr></thead>
        <tbody>
          <tr>
            <td>{report.headcount.active}</td>
            <td>{report.headcount.on_leave}</td>
            <td>{report.headcount.terminated}</td>
            <td>{report.missing_compensation_count}</td>
          </tr>
        </tbody>
      </table>

      <h2>By currency</h2>
      <CurrencyTable rows={report.native_totals} />

      <h2>Reporting currency ({report.reporting_total.currency})</h2>
      <p className="note">{report.reporting_total.methodology}</p>
      <table>
        <thead>
          <tr>
            <th>Total annualized base pay</th>
            <th>Average</th>
            <th>Included</th>
            <th>Excluded, no rate</th>
            <th>Rate date</th>
          </tr>
        </thead>
        <tbody>
          <tr>
            <td>{report.reporting_total.total_annual} {report.reporting_total.currency}</td>
            <td>{report.reporting_total.average_annual ?? "—"}</td>
            <td>{report.reporting_total.included_count}</td>
            <td>{report.reporting_total.excluded_count}</td>
            <td>{report.reporting_total.rate_as_of}</td>
          </tr>
        </tbody>
      </table>

      <h2>By country</h2>
      <GroupTable groups={report.by_country} />
      <h2>By department</h2>
      <GroupTable groups={report.by_department} />
    </>
  )
}

function CurrencyTable({ rows }: { rows: CurrencyTotal[] }) {
  return (
    <table>
      <thead>
        <tr><th>Currency</th><th>Employees</th><th>Total</th><th>Average</th><th>Median</th></tr>
      </thead>
      <tbody>
        {rows.map((row) => (
          <tr key={row.currency}>
            <td>{row.currency}</td>
            <td>{row.employee_count}</td>
            <td>{row.total_annual}</td>
            <td>{row.average_annual ?? "—"}</td>
            <td>{row.median_annual ?? "—"}</td>
          </tr>
        ))}
      </tbody>
    </table>
  )
}

function GroupTable({ groups }: { groups: Group[] }) {
  return (
    <table>
      <thead>
        <tr><th>Group</th><th>Currency</th><th>Employees</th><th>Total</th><th>Average</th><th>Median</th></tr>
      </thead>
      <tbody>
        {groups.flatMap((group) =>
          group.by_currency.length === 0
            ? [[group.label, "—", group.employee_count, "—", "—", "—", `${group.key}-none`] as const]
            : group.by_currency.map((row) => [group.label, row.currency, row.employee_count, row.total_annual, row.average_annual ?? "—", row.median_annual ?? "—", `${group.key}-${row.currency}`] as const)
        ).map(([label, currency, count, total, average, median, key]) => (
          <tr key={key}>
            <td>{label}</td>
            <td>{currency}</td>
            <td>{count}</td>
            <td>{total}</td>
            <td>{average}</td>
            <td>{median}</td>
          </tr>
        ))}
      </tbody>
    </table>
  )
}
