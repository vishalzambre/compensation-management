import { useEffect, useState } from "react"
import { Link, NavLink, Navigate, Route, Routes, useNavigate } from "react-router-dom"
import { api, ApiError } from "./api"
import { EditEmployee } from "./pages/EditEmployee"
import { EmployeeDetail } from "./pages/EmployeeDetail"
import { Employees } from "./pages/Employees"
import { ImportEmployees } from "./pages/ImportEmployees"
import { NewEmployee } from "./pages/NewEmployee"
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

  if (user === undefined) return <main className="container-fluid py-4">Loading…</main>

  return (
    <>
      {user && (
        <nav className="navbar navbar-expand bg-body-tertiary border-bottom">
          <div className="container-fluid">
            <Link className="navbar-brand" to="/employees">Compensation</Link>
            <div className="navbar-nav me-auto">
              <NavLink className={navClass} to="/employees">Employees</NavLink>
              <NavLink className={navClass} to="/report">Report</NavLink>
            </div>
            <span className="navbar-text me-3">{user.email}</span>
            <button className="btn btn-outline-secondary btn-sm" type="button" onClick={signOut}>Sign out</button>
          </div>
        </nav>
      )}
      <main className="container-fluid py-4">
        <Routes>
          <Route path="/" element={user ? <Navigate to="/employees" /> : <Login onSuccess={setUser} />} />
          <Route path="/employees" element={user ? <Employees /> : <Navigate to="/" />} />
          <Route path="/employees/new" element={user ? <NewEmployee /> : <Navigate to="/" />} />
          <Route path="/employees/import" element={user ? <ImportEmployees /> : <Navigate to="/" />} />
          <Route path="/employees/:id" element={user ? <EmployeeDetail /> : <Navigate to="/" />} />
          <Route path="/employees/:id/edit" element={user ? <EditEmployee /> : <Navigate to="/" />} />
          <Route path="/report" element={user ? <Report /> : <Navigate to="/" />} />
        </Routes>
      </main>
    </>
  )
}

function navClass({ isActive }: { isActive: boolean }) {
  return `nav-link${isActive ? " active" : ""}`
}

export function errorText(error: unknown) {
  return error instanceof ApiError ? error.message : "Something went wrong."
}
