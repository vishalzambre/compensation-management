import { useEffect, useState } from "react"
import { api, Currency, CurrencyTotal, Dashboard, Group } from "../api"
import { errorText } from "../App"
import { formatMoney } from "../money"
import { exponentFor, useReferenceData } from "../referenceData"

export function Report() {
  const [asOf, setAsOf] = useState("")
  const [report, setReport] = useState<Dashboard | null>(null)
  const [byDesignation, setByDesignation] = useState<Group[]>([])
  const [message, setMessage] = useState<string | null>(null)
  const { currencies } = useReferenceData()

  useEffect(() => {
    const params = new URLSearchParams()
    if (asOf) params.set("as_of", asOf)
    const designationParams = new URLSearchParams(params)
    designationParams.set("group_by", "designation")
    Promise.all([
      api<{ data: Dashboard }>(`/api/v1/dashboard?${params}`),
      api<{ data: Group[] }>(`/api/v1/analytics/compensation?${designationParams}`)
    ])
      .then(([dashboard, designations]) => {
        setReport(dashboard.data)
        setByDesignation(designations.data)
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
      {report && <ReportTables report={report} byDesignation={byDesignation} currencies={currencies} />}
    </section>
  )
}

export function ReportTables({ report, byDesignation, currencies }: { report: Dashboard; byDesignation: Group[]; currencies: Currency[] }) {
  const money = (amount: string | null, code: string) => (amount === null ? "—" : `${formatMoney(amount, exponentFor(currencies, code))} ${code}`)
  const reporting = report.reporting_total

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
      <CurrencyTable rows={report.native_totals} money={money} />

      <h2 className="h5 mt-4">Reporting currency ({reporting.currency})</h2>
      <p className="text-body-secondary">{reporting.methodology}</p>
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
            <td>{money(reporting.total_annual, reporting.currency)}</td>
            <td>{money(reporting.average_annual, reporting.currency)}</td>
            <td>{reporting.included_count}</td>
            <td>{reporting.excluded_count}</td>
            <td>{reporting.rate_as_of}</td>
          </tr>
        </tbody>
      </table>

      <h2 className="h5 mt-4">By country</h2>
      <GroupTable groups={report.by_country} money={money} />
      <h2 className="h5 mt-4">By department</h2>
      <GroupTable groups={report.by_department} money={money} />
      <h2 className="h5 mt-4">By designation</h2>
      <GroupTable groups={byDesignation} money={money} />
    </>
  )
}

type Money = (amount: string | null, code: string) => string

function CurrencyTable({ rows, money }: { rows: CurrencyTotal[]; money: Money }) {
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
            <td className="text-end text-nowrap">{money(row.total_annual, row.currency)}</td>
            <td className="text-end text-nowrap">{money(row.average_annual, row.currency)}</td>
            <td className="text-end text-nowrap">{money(row.median_annual, row.currency)}</td>
          </tr>
        ))}
      </tbody>
    </table>
    </div>
  )
}

function GroupTable({ groups, money }: { groups: Group[]; money: Money }) {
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
            : group.by_currency.map((row) => [
                group.label,
                row.currency,
                row.employee_count,
                money(row.total_annual, row.currency),
                money(row.average_annual, row.currency),
                money(row.median_annual, row.currency),
                `${group.key}-${row.currency}`
              ] as const)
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
