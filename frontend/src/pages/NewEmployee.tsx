import { cloneElement, FormEvent, ReactElement, useId, useState } from "react"
import { Link, useNavigate } from "react-router-dom"
import { api, ApiError } from "../api"
import { errorText } from "../App"
import { ReferenceData, useReferenceData } from "../referenceData"

export type IdentityValues = {
  first_name: string
  last_name: string
  email: string
  department_id: string
  designation_id: string
  country_code: string
  joined_on: string
  status: string
}

export type NewEmployeeValues = {
  employee_code: string
  first_name: string
  last_name: string
  email: string
  department_id: string
  designation_id: string
  country_code: string
  joined_on: string
  status: string
  includePay: boolean
  amount: string
  currency: string
  pay_frequency: string
  weekly_hours: string
  weeks_per_year: string
  effective_on: string
}

const EMPTY: NewEmployeeValues = {
  employee_code: "",
  first_name: "",
  last_name: "",
  email: "",
  department_id: "",
  designation_id: "",
  country_code: "",
  joined_on: "",
  status: "active",
  includePay: false,
  amount: "",
  currency: "",
  pay_frequency: "annual",
  weekly_hours: "40",
  weeks_per_year: "52",
  effective_on: ""
}

const SERVER_FIELDS: Record<string, keyof NewEmployeeValues> = {
  currency_code: "currency"
}

// Checks the person fields shared by the add and edit forms, using the same
// rules the API enforces.
export function validateIdentity(values: IdentityValues): Partial<Record<keyof IdentityValues, string>> {
  const errors: Partial<Record<keyof IdentityValues, string>> = {}
  const text = (key: keyof IdentityValues, message: string) => {
    if (values[key].trim() === "") errors[key] = message
  }

  text("first_name", "Enter a first name.")
  text("last_name", "Enter a last name.")
  if (values.email.trim() === "") errors.email = "Enter an email address."
  else if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(values.email.trim())) errors.email = "Enter a valid email address."
  text("department_id", "Choose a department.")
  text("designation_id", "Choose a designation.")
  text("country_code", "Choose a country.")
  text("joined_on", "Enter the date joined.")
  if (!["active", "on_leave", "terminated"].includes(values.status)) errors.status = "Choose a status."
  return errors
}

export function validateNewEmployee(values: NewEmployeeValues): Partial<Record<keyof NewEmployeeValues, string>> {
  const errors: Partial<Record<keyof NewEmployeeValues, string>> = {}
  const text = (key: keyof NewEmployeeValues, message: string) => {
    if (String(values[key]).trim() === "") errors[key] = message
  }

  text("employee_code", "Enter an employee code.")
  Object.assign(errors, validateIdentity(values))

  if (!values.includePay) return errors

  if (!positiveAmount(values.amount)) {
    errors.amount = "Enter an amount greater than zero, with at most 4 decimal places."
  }
  text("currency", "Choose a currency.")
  if (!["annual", "monthly", "hourly"].includes(values.pay_frequency)) errors.pay_frequency = "Choose a pay frequency."
  text("effective_on", "Enter the date this pay starts.")
  if (values.pay_frequency === "hourly") {
    if (!inRange(values.weekly_hours, 0, 80, false)) errors.weekly_hours = "Enter weekly hours greater than 0 and at most 80."
    if (!inRange(values.weeks_per_year, 1, 52, true)) errors.weeks_per_year = "Enter weeks per year from 1 to 52."
  }

  return errors
}

export function NewEmployee() {
  const navigate = useNavigate()
  const [values, setValues] = useState(EMPTY)
  const [errors, setErrors] = useState<Partial<Record<keyof NewEmployeeValues, string>>>({})
  const [formError, setFormError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)
  const { departments, designations, countries, currencies, ready, error: loadError } = useReferenceData()

  function update<K extends keyof NewEmployeeValues>(key: K, value: NewEmployeeValues[K]) {
    setValues((current) => ({ ...current, [key]: value }))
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
    const nextErrors = validateNewEmployee(values)
    setErrors(nextErrors)
    if (Object.keys(nextErrors).length > 0) {
      setFormError("Fix the highlighted fields before saving.")
      return
    }

    const body: Record<string, unknown> = {
      employee_code: values.employee_code.trim(),
      first_name: values.first_name.trim(),
      last_name: values.last_name.trim(),
      email: values.email.trim(),
      department_id: Number(values.department_id),
      designation_id: Number(values.designation_id),
      country_code: values.country_code,
      joined_on: values.joined_on,
      status: values.status
    }
    if (values.includePay) {
      body.compensation = {
        amount: values.amount.trim(),
        currency: values.currency,
        pay_frequency: values.pay_frequency,
        weekly_hours: values.pay_frequency === "hourly" ? values.weekly_hours.trim() : null,
        weeks_per_year: values.pay_frequency === "hourly" ? values.weeks_per_year.trim() : null,
        effective_on: values.effective_on
      }
    }

    setSaving(true)
    setFormError(null)
    try {
      const created = await api<{ data: { id: number } }>("/api/v1/employees", { method: "POST", body: JSON.stringify(body) })
      navigate(`/employees/${created.data.id}`, { replace: true })
    } catch (error) {
      setSaving(false)
      setFormError(errorText(error))
      if (error instanceof ApiError) setErrors(serverErrors(error))
    }
  }

  if (!ready) return <p>{loadError ?? "Loading…"}</p>

  return (
    <form className="col-lg-8" onSubmit={submit} noValidate>
      <h1 className="h3">Add employee</h1>
      <p><Link to="/employees">Back to employees</Link></p>
      <fieldset className="border rounded p-3 mb-4">
        <legend className="float-none w-auto px-2 fs-6">Person</legend>
        <Field label="Employee code" error={errors.employee_code}>
          <input value={values.employee_code} autoComplete="off" onChange={(event) => update("employee_code", event.target.value)} />
        </Field>
        <IdentityFields values={values} errors={errors} onChange={update} reference={{ departments, designations, countries }} />
      </fieldset>

      <fieldset className="border rounded p-3 mb-4">
        <legend className="float-none w-auto px-2 fs-6">Starting pay</legend>
        <div className="form-check mb-2">
          <input
            className="form-check-input"
            id="include-pay"
            type="checkbox"
            checked={values.includePay}
            onChange={(event) => update("includePay", event.target.checked)}
          />
          <label className="form-check-label" htmlFor="include-pay">Add starting pay now</label>
        </div>
        <p className="text-body-secondary">Leave this off when pay is not known yet. The person is counted as missing compensation until a rate is added.</p>
        {values.includePay && (
          <>
            <Field label="Amount" error={errors.amount}>
              <input inputMode="decimal" value={values.amount} onChange={(event) => update("amount", event.target.value)} />
            </Field>
            <Field label="Currency" error={errors.currency}>
              <select value={values.currency} onChange={(event) => update("currency", event.target.value)}>
                <option value="">Choose…</option>
                {currencies.map((item) => <option key={item.code} value={item.code}>{item.code}</option>)}
              </select>
            </Field>
            <Field label="Pay frequency" error={errors.pay_frequency}>
              <select value={values.pay_frequency} onChange={(event) => update("pay_frequency", event.target.value)}>
                <option value="annual">Annual</option>
                <option value="monthly">Monthly</option>
                <option value="hourly">Hourly</option>
              </select>
            </Field>
            {values.pay_frequency === "hourly" && (
              <>
                <Field label="Weekly hours" error={errors.weekly_hours}>
                  <input inputMode="decimal" value={values.weekly_hours} onChange={(event) => update("weekly_hours", event.target.value)} />
                </Field>
                <Field label="Weeks per year" error={errors.weeks_per_year}>
                  <input inputMode="decimal" value={values.weeks_per_year} onChange={(event) => update("weeks_per_year", event.target.value)} />
                </Field>
              </>
            )}
            <Field label="Effective on" error={errors.effective_on}>
              <input type="date" value={values.effective_on} onChange={(event) => update("effective_on", event.target.value)} />
            </Field>
          </>
        )}
      </fieldset>

      {formError && <p className="alert alert-danger" role="alert">{formError}</p>}
      <button className="btn btn-primary" type="submit" disabled={saving}>{saving ? "Saving…" : "Save employee"}</button>
    </form>
  )
}

// Person fields shared by the add and edit forms. Employee code is not here
// because it is set once on create and cannot change.
export function IdentityFields({
  values,
  errors,
  onChange,
  reference
}: {
  values: IdentityValues
  errors: Partial<Record<keyof IdentityValues, string>>
  onChange: (key: keyof IdentityValues, value: string) => void
  reference: Pick<ReferenceData, "departments" | "designations" | "countries">
}) {
  return (
    <>
      <Field label="First name" error={errors.first_name}>
        <input value={values.first_name} autoComplete="given-name" onChange={(event) => onChange("first_name", event.target.value)} />
      </Field>
      <Field label="Last name" error={errors.last_name}>
        <input value={values.last_name} autoComplete="family-name" onChange={(event) => onChange("last_name", event.target.value)} />
      </Field>
      <Field label="Email" error={errors.email}>
        <input type="email" value={values.email} autoComplete="email" onChange={(event) => onChange("email", event.target.value)} />
      </Field>
      <Field label="Department" error={errors.department_id}>
        <select value={values.department_id} onChange={(event) => onChange("department_id", event.target.value)}>
          <option value="">Choose…</option>
          {reference.departments.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
        </select>
      </Field>
      <Field label="Designation" error={errors.designation_id}>
        <select value={values.designation_id} onChange={(event) => onChange("designation_id", event.target.value)}>
          <option value="">Choose…</option>
          {reference.designations.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
        </select>
      </Field>
      <Field label="Country" error={errors.country_code}>
        <select value={values.country_code} onChange={(event) => onChange("country_code", event.target.value)}>
          <option value="">Choose…</option>
          {reference.countries.map((item) => <option key={item.code} value={item.code}>{item.name}</option>)}
        </select>
      </Field>
      <Field label="Date joined" error={errors.joined_on}>
        <input type="date" value={values.joined_on} onChange={(event) => onChange("joined_on", event.target.value)} />
      </Field>
      <Field label="Status" error={errors.status}>
        <select value={values.status} onChange={(event) => onChange("status", event.target.value)}>
          <option value="active">Active</option>
          <option value="on_leave">On leave</option>
          <option value="terminated">Terminated</option>
        </select>
      </Field>
    </>
  )
}

export function Field({ label, error, children }: { label: string; error?: string; children: ReactElement<{ id?: string; className?: string; "aria-invalid"?: boolean; "aria-describedby"?: string }> }) {
  const id = useId()
  const errorId = `${id}-error`
  const controlClass = children.type === "select" ? "form-select" : "form-control"
  const control = cloneElement(children, {
    id,
    className: error ? `${controlClass} is-invalid` : controlClass,
    "aria-invalid": Boolean(error),
    "aria-describedby": error ? errorId : undefined
  })

  return (
    <div className="mb-3">
      <label className="form-label" htmlFor={id}>{label}</label>
      {control}
      {error && <div id={errorId} className="invalid-feedback">{error}</div>}
    </div>
  )
}

function positiveAmount(value: string) {
  const amount = value.trim()
  if (!/^\d{1,15}(\.\d{1,4})?$/.test(amount)) return false
  return !/^0+(\.0+)?$/.test(amount)
}

function inRange(value: string, minimum: number, maximum: number, allowMinimum: boolean) {
  const text = value.trim()
  if (!/^\d{1,2}(\.\d{1,2})?$/.test(text)) return false
  const number = Number(text)
  if (Number.isNaN(number)) return false
  return (allowMinimum ? number >= minimum : number > minimum) && number <= maximum
}

function serverErrors(error: ApiError): Partial<Record<keyof NewEmployeeValues, string>> {
  const errors: Partial<Record<keyof NewEmployeeValues, string>> = {}
  for (const detail of error.details) {
    const field = SERVER_FIELDS[detail.field] ?? detail.field
    if (field in EMPTY) errors[field as keyof NewEmployeeValues] = detail.message
  }
  return errors
}
