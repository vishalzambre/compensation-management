import { FormEvent, useEffect, useState } from "react"
import { Link, useNavigate, useParams } from "react-router-dom"
import { api, ApiError, Employee } from "../api"
import { errorText } from "../App"
import { useReferenceData } from "../referenceData"
import { IdentityFields, IdentityValues, validateIdentity } from "./NewEmployee"

type Errors = Partial<Record<keyof IdentityValues, string>>

export function EditEmployee() {
  const { id } = useParams()
  const navigate = useNavigate()
  const reference = useReferenceData()
  const [employee, setEmployee] = useState<Employee | null>(null)
  const [values, setValues] = useState<IdentityValues | null>(null)
  const [errors, setErrors] = useState<Errors>({})
  const [formError, setFormError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  useEffect(() => {
    api<{ data: Employee }>(`/api/v1/employees/${id}`)
      .then((payload) => {
        setEmployee(payload.data)
        setValues(identityOf(payload.data))
      })
      .catch((error) => setFormError(errorText(error)))
  }, [id])

  function update(key: keyof IdentityValues, value: string) {
    setValues((current) => current && { ...current, [key]: value })
    setFormError(null)
    setErrors((current) => {
      if (!current[key]) return current
      const next = { ...current }
      delete next[key]
      return next
    })
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!values) return
    const nextErrors = validateIdentity(values)
    setErrors(nextErrors)
    if (Object.keys(nextErrors).length > 0) {
      setFormError("Fix the highlighted fields before saving.")
      return
    }

    setSaving(true)
    try {
      await api(`/api/v1/employees/${id}`, {
        method: "PATCH",
        body: JSON.stringify({
          first_name: values.first_name.trim(),
          last_name: values.last_name.trim(),
          email: values.email.trim(),
          department_id: Number(values.department_id),
          designation_id: Number(values.designation_id),
          country_code: values.country_code,
          joined_on: values.joined_on,
          status: values.status
        })
      })
      navigate(`/employees/${id}`)
    } catch (error) {
      setSaving(false)
      setFormError(errorText(error))
      if (error instanceof ApiError) setErrors(fieldErrors(error, values))
    }
  }

  if (!employee || !values || !reference.ready) return <p>{formError ?? reference.error ?? "Loading…"}</p>

  return (
    <form className="col-lg-8" onSubmit={submit} noValidate>
      <h1 className="h3">Edit {employee.first_name} {employee.last_name}</h1>
      <p><Link to={`/employees/${id}`}>Back to employee</Link></p>
      <fieldset className="border rounded p-3 mb-4">
        <legend className="float-none w-auto px-2 fs-6">Person</legend>
        <p className="text-body-secondary">Employee code {employee.employee_code} cannot change. Pay changes are a new revision on the employee page.</p>
        <IdentityFields values={values} errors={errors} onChange={update} reference={reference} />
      </fieldset>
      {formError && <p className="alert alert-danger" role="alert">{formError}</p>}
      <button className="btn btn-primary" type="submit" disabled={saving}>{saving ? "Saving…" : "Save changes"}</button>
    </form>
  )
}

function identityOf(employee: Employee): IdentityValues {
  return {
    first_name: employee.first_name,
    last_name: employee.last_name,
    email: employee.email,
    department_id: String(employee.department.id),
    designation_id: String(employee.designation.id),
    country_code: employee.country.code,
    joined_on: employee.joined_on,
    status: employee.status
  }
}

function fieldErrors(error: ApiError, values: IdentityValues): Errors {
  const errors: Errors = {}
  for (const detail of error.details) {
    if (detail.field in values) errors[detail.field as keyof IdentityValues] = detail.message
  }
  return errors
}
