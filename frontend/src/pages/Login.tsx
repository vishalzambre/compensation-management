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
    <form onSubmit={submit} className="grid">
      <h1>Sign in</h1>
      <label>
        Email
        <input value={email} onChange={(event) => setEmail(event.target.value)} autoComplete="username" />
      </label>
      <label>
        Password
        <input type="password" value={password} onChange={(event) => setPassword(event.target.value)} autoComplete="current-password" />
      </label>
      <button type="submit">Sign in</button>
      {message && <p className="error">{message}</p>}
    </form>
  )
}
