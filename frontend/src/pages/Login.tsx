import { FormEvent, useState } from "react"
import { api } from "../api"
import { errorText } from "../App"

type User = { id: number; email: string; name: string; role: string }

export function Login({ onSuccess }: { onSuccess: (user: User) => void }) {
  const [email, setEmail] = useState("")
  const [password, setPassword] = useState("")
  const [message, setMessage] = useState<string | null>(null)

  async function submit(event: FormEvent) {
    event.preventDefault()
    setMessage(null)
    try {
      const payload = await api<{ data: User }>("/api/v1/session", {
        method: "POST",
        body: JSON.stringify({ email, password })
      })
      onSuccess(payload.data)
    } catch (error) {
      setMessage(errorText(error))
    }
  }

  return (
    <div className="row justify-content-center">
      <form className="col-sm-8 col-md-5 col-lg-4" onSubmit={submit}>
        <h1 className="h3 mb-4">Sign in</h1>
        <div className="mb-3">
          <label className="form-label" htmlFor="email">Email</label>
          <input id="email" className="form-control" value={email} onChange={(event) => setEmail(event.target.value)} autoComplete="username" />
        </div>
        <div className="mb-3">
          <label className="form-label" htmlFor="password">Password</label>
          <input id="password" className="form-control" type="password" value={password} onChange={(event) => setPassword(event.target.value)} autoComplete="current-password" />
        </div>
        <button className="btn btn-primary" type="submit">Sign in</button>
        {message && <p className="alert alert-danger mt-3" role="alert">{message}</p>}
      </form>
    </div>
  )
}
