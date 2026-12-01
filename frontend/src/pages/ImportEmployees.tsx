import { FormEvent, useState } from "react"
import { Link } from "react-router-dom"
import { api, ImportResult } from "../api"
import { errorText } from "../App"

const COLUMNS = [
  "employee_code", "first_name", "last_name", "email", "department", "designation", "country_code", "joined_on", "status",
  "amount", "currency", "pay_frequency", "weekly_hours", "weeks_per_year", "effective_on"
]

export function ImportEmployees() {
  const [result, setResult] = useState<ImportResult | null>(null)
  const [message, setMessage] = useState<string | null>(null)
  const [uploading, setUploading] = useState(false)

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const form = new FormData(event.currentTarget)
    const file = form.get("file")
    if (!(file instanceof File) || file.size === 0) {
      setMessage("Choose a CSV file.")
      return
    }

    setUploading(true)
    setMessage(null)
    setResult(null)
    try {
      const payload = await api<{ data: ImportResult }>("/api/v1/imports/employees", { method: "POST", body: form })
      setResult(payload.data)
    } catch (error) {
      setMessage(errorText(error))
    } finally {
      setUploading(false)
    }
  }

  return (
    <section className="col-lg-10">
      <h1 className="h3">Import employees</h1>
      <p><Link to="/employees">Back to employees</Link></p>
      <p>
        Upload a CSV with these columns. Department and designation are names that must already exist.
        Leave the pay columns empty to change only the person. A row for an existing employee code
        updates that person, and pay columns add a revision from <code>effective_on</code>.
        Annualized pay is calculated by the server. Up to 5 MB.
      </p>
      <p><code className="text-break">{COLUMNS.join(",")}</code></p>
      <form className="row g-3 align-items-end mb-4" onSubmit={submit}>
        <div className="col-md-6">
          <label className="form-label w-100 mb-0">CSV file
            <input className="form-control" name="file" type="file" accept=".csv,text/csv" />
          </label>
        </div>
        <div className="col-auto">
          <button className="btn btn-primary" type="submit" disabled={uploading}>{uploading ? "Importing…" : "Import"}</button>
        </div>
      </form>
      {message && <p className="alert alert-danger" role="alert">{message}</p>}
      {result && <ImportSummary result={result} />}
    </section>
  )
}

export function ImportSummary({ result }: { result: ImportResult }) {
  return (
    <>
      <p className={`alert ${result.failed > 0 ? "alert-warning" : "alert-success"}`} role="status">
        {result.created} created, {result.updated} updated, {result.failed} failed.
        {result.failed > 0 && " Valid rows were saved. Fix the rows below and import them again."}
      </p>
      {result.errors.length > 0 && (
        <>
          {result.failed > result.errors.length && <p>Showing the first {result.errors.length} of {result.failed} failed rows.</p>}
          <div className="table-responsive">
            <table className="table table-striped">
              <thead><tr><th>Row (after the header)</th><th>Problems</th></tr></thead>
              <tbody>
                {result.errors.map((error) => (
                  <tr key={error.row}>
                    <td>{error.row}</td>
                    <td>{error.messages.join("; ")}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </>
      )}
    </>
  )
}
