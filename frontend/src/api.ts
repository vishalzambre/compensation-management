export type ApiFieldError = { field: string; message: string }

export class ApiError extends Error {
  status: number
  details: ApiFieldError[]

  constructor(message: string, status: number, details: ApiFieldError[] = []) {
    super(message)
    this.status = status
    this.details = details
  }
}

export async function api<T>(path: string, options: RequestInit = {}): Promise<T> {
  const headers = new Headers(options.headers)
  const isUpload = options.body instanceof FormData
  if (options.body && !isUpload && !headers.has("Content-Type")) headers.set("Content-Type", "application/json")

  const response = await fetch(path, { credentials: "include", ...options, headers })
  if (response.status === 204) return undefined as T

  const isJson = response.headers.get("content-type")?.includes("json")
  const payload = isJson ? await response.json() : await response.text()
  if (!response.ok) {
    const message = typeof payload === "object" && payload?.error?.message ? payload.error.message : response.statusText
    throw new ApiError(message, response.status, fieldErrors(payload))
  }
  return payload as T
}

function fieldErrors(payload: unknown): ApiFieldError[] {
  if (typeof payload !== "object" || payload === null) return []
  const details = (payload as { error?: { details?: unknown } }).error?.details
  if (!Array.isArray(details)) return []

  return details.flatMap((item) => {
    if (typeof item !== "object" || item === null) return []
    const field = (item as { field?: unknown }).field
    const message = (item as { message?: unknown }).message
    if (typeof field !== "string" || typeof message !== "string") return []
    return [{ field, message }]
  })
}

export type Compensation = {
  id: number
  amount: string
  currency: string
  pay_frequency: "annual" | "monthly" | "hourly"
  weekly_hours: string | null
  weeks_per_year: string | null
  annual_amount: string
  effective_on: string
  superseded_on: string | null
}

export type Employee = {
  id: number
  employee_code: string
  first_name: string
  last_name: string
  email: string
  department: { id: number; name: string }
  designation: { id: number; name: string }
  country: { code: string; name: string }
  joined_on: string
  status: string
  current_compensation: Compensation | null
  compensation_count?: number
}

export type CurrencyTotal = {
  currency: string
  employee_count: number
  total_annual: string
  average_annual: string | null
  median_annual: string | null
}

export type Dashboard = {
  as_of: string
  population: string
  headcount: { active: number; on_leave: number; terminated: number }
  missing_compensation_count: number
  native_totals: CurrencyTotal[]
  reporting_total: {
    currency: string
    total_annual: string
    average_annual: string | null
    included_count: number
    excluded_count: number
    rate_as_of: string
    methodology: string
  }
  by_country: Group[]
  by_department: Group[]
}

export type Group = {
  key: string | number
  label: string
  employee_count: number
  missing_compensation_count: number
  by_currency: CurrencyTotal[]
}

export type Option = { id: number; name: string }
export type Country = { code: string; name: string }
export type Currency = { code: string; minor_unit_exponent: number }

export type AuditLog = {
  id: number
  action: string
  actor: { id: number; name: string } | null
  changeset: Record<string, [unknown, unknown]>
  created_at: string
}

export type ImportResult = {
  created: number
  updated: number
  failed: number
  errors: { row: number; messages: string[] }[]
}
