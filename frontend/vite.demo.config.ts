import react from "@vitejs/plugin-react"
import { defineConfig } from "vite"

const railsPort = process.env.DEMO_RAILS_PORT ?? "3001"
const vitePort = Number(process.env.DEMO_VITE_PORT ?? "5174")

// Separate from vite.config.ts so a recording can run while bin/dev
// is already using ports 3000 and 5173.
export default defineConfig({
  plugins: [react()],
  server: {
    port: vitePort,
    strictPort: true,
    proxy: {
      "/api": `http://127.0.0.1:${railsPort}`
    }
  }
})
