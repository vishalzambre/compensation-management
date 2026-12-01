import { useEffect, useState } from "react"
import { Link, Navigate, Route, Routes, useNavigate } from "react-router-dom"
import { api, ApiError } from "./api"
import { EmployeeDetail } from "./pages/EmployeeDetail"
import { Employees } from "./pages/Employees"
import { Login } from "./pages/Login"
import { Report } from "./pages/Report"

type User = { id: number; email: string; name: string; role: string }

export function App() {
  const [user, setUser] = useState<User | null | undefined>(undefined)
  const navigate = useNavigate()

  useEffect(() => {
    api<{ data: User }>("/api/v1/session")
      .then((payload) => setUser(payload.data))
      .catch(() => setUser(null))
  }, [])

  async function signOut() {
    await api("/api/v1/session", { method: "DELETE" })
    setUser(null)
    navigate("/")
  }

  if (user === undefined) return <main>Loading…</main>

  return (
    <>
      {user && (
        <header>
          <strong>Compensation</strong>
          <Link to="/employees">Employees</Link>
          <Link to="/report">Report</Link>
          <span>{user.email}</span>
          <button type="button" onClick={signOut}>Sign out</button>
        </header>
      )}
      <main>
        <Routes>
          <Route path="/" element={user ? <Navigate to="/employees" /> : <Login onSuccess={setUser} />} />
          <Route path="/employees" element={user ? <Employees /> : <Navigate to="/" />} />
          <Route path="/employees/:id" element={user ? <EmployeeDetail /> : <Navigate to="/" />} />
          <Route path="/report" element={user ? <Report /> : <Navigate to="/" />} />
        </Routes>
      </main>
    </>
  )
}

export function errorText(error: unknown) {
  return error instanceof ApiError ? error.message : "Something went wrong."
}
