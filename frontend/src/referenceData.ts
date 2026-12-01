import { useEffect, useState } from "react"
import { api, Country, Currency, Option } from "./api"
import { errorText } from "./App"

export type ReferenceData = {
  departments: Option[]
  designations: Option[]
  countries: Country[]
  currencies: Currency[]
}

const EMPTY: ReferenceData = { departments: [], designations: [], countries: [], currencies: [] }

// Loads the lists every form and filter chooses from. `ready` stays false
// until all four arrive, so a select never renders half-filled.
export function useReferenceData() {
  const [data, setData] = useState<ReferenceData>(EMPTY)
  const [ready, setReady] = useState(false)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    Promise.all([
      api<{ data: Option[] }>("/api/v1/departments"),
      api<{ data: Option[] }>("/api/v1/designations"),
      api<{ data: Country[] }>("/api/v1/countries"),
      api<{ data: Currency[] }>("/api/v1/currencies")
    ]).then(([departments, designations, countries, currencies]) => {
      setData({ departments: departments.data, designations: designations.data, countries: countries.data, currencies: currencies.data })
      setReady(true)
    }).catch((caught) => setError(errorText(caught)))
  }, [])

  return { ...data, ready, error }
}

// Minor-unit exponent for a currency code. Falls back to 2 only while the
// currency list is still loading.
export function exponentFor(currencies: Currency[], code: string) {
  return currencies.find((item) => item.code === code)?.minor_unit_exponent ?? 2
}
