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
      <h1 className="h3">Annualized base pay</h1>
      <div className="col-sm-4 col-md-3 mb-3">
        <label className="form-label">As of
          <input className="form-control" type="date" value={asOf} onChange={(event) => setAsOf(event.target.value)} />
        </label>
      </div>
      {message && <p className="alert alert-danger">{message}</p>}
      {report && <ReportTables report={report} />}
    </section>
  )
}

export function ReportTables({ report }: { report: Dashboard }) {
  return (
    <>
      <h2 className="h5 mt-4">Headcount</h2>
      <table className="table table-striped">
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

      <h2 className="h5 mt-4">By currency</h2>
      <CurrencyTable rows={report.native_totals} />

      <h2 className="h5 mt-4">Reporting currency ({report.reporting_total.currency})</h2>
      <p className="text-body-secondary">{report.reporting_total.methodology}</p>
      <table className="table table-striped">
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

      <h2 className="h5 mt-4">By country</h2>
      <GroupTable groups={report.by_country} />
      <h2 className="h5 mt-4">By department</h2>
      <GroupTable groups={report.by_department} />
    </>
  )
}

function CurrencyTable({ rows }: { rows: CurrencyTotal[] }) {
  return (
    <div className="table-responsive">
    <table className="table table-striped table-hover">
      <thead>
        <tr><th>Currency</th><th className="text-end">Employees</th><th className="text-end">Total</th><th className="text-end">Average</th><th className="text-end">Median</th></tr>
      </thead>
      <tbody>
        {rows.map((row) => (
          <tr key={row.currency}>
            <td>{row.currency}</td>
            <td className="text-end">{row.employee_count}</td>
            <td className="text-end text-nowrap">{row.total_annual}</td>
            <td className="text-end text-nowrap">{row.average_annual ?? "—"}</td>
            <td className="text-end text-nowrap">{row.median_annual ?? "—"}</td>
          </tr>
        ))}
      </tbody>
    </table>
    </div>
  )
}

function GroupTable({ groups }: { groups: Group[] }) {
  return (
    <div className="table-responsive">
    <table className="table table-striped table-hover">
      <thead>
        <tr><th>Group</th><th>Currency</th><th className="text-end">Employees</th><th className="text-end">Total</th><th className="text-end">Average</th><th className="text-end">Median</th></tr>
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
            <td className="text-end">{count}</td>
            <td className="text-end text-nowrap">{total}</td>
            <td className="text-end text-nowrap">{average}</td>
            <td className="text-end text-nowrap">{median}</td>
          </tr>
        ))}
      </tbody>
    </table>
    </div>
  )
}
