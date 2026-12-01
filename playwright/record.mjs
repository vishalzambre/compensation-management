// Drive the HR walkthrough in Chromium and save a WebM under output/.
// Expects the app at DEMO_BASE_URL (default http://localhost:5174) and a
// freshly seeded database. playwright/record.sh does both before it runs this.
import { mkdir } from "node:fs/promises"
import path from "node:path"
import { fileURLToPath } from "node:url"
import { chromium } from "playwright"

const root = path.dirname(fileURLToPath(import.meta.url))
const outputDir = path.join(root, "output")
const csvPath = path.join(root, "fixtures", "demo-import.csv")
const BASE = process.env.DEMO_BASE_URL ?? "http://localhost:5174"
const SIZE = { width: 1280, height: 800 }

await mkdir(outputDir, { recursive: true })

const browser = await chromium.launch()
const context = await browser.newContext({
  viewport: SIZE,
  deviceScaleFactor: 1,
  recordVideo: { dir: outputDir, size: SIZE }
})

// Caption bar and a visible cursor, injected into every page load.
await context.addInitScript(() => {
  const install = () => {
    if (document.getElementById("demo-caption")) return
    const style = document.createElement("style")
    style.textContent = `
      #demo-caption { position: fixed; left: 50%; bottom: 28px; transform: translateX(-50%); z-index: 99999;
        max-width: 960px; padding: 12px 22px; border-radius: 10px; background: rgba(20, 24, 33, .92); color: #fff;
        font: 500 19px/1.4 -apple-system, "Segoe UI", sans-serif; text-align: center; box-shadow: 0 6px 24px rgba(0,0,0,.25);
        transition: opacity .35s; pointer-events: none; }
      #demo-caption:empty { opacity: 0; }
      #demo-cursor { position: fixed; z-index: 100000; width: 22px; height: 22px; margin: -11px 0 0 -11px; border-radius: 50%;
        background: rgba(13, 110, 253, .35); border: 2px solid rgba(13, 110, 253, .9); pointer-events: none;
        transition: transform .12s; left: -40px; top: -40px; }
      #demo-cursor.down { transform: scale(.7); background: rgba(13, 110, 253, .6); }`
    document.head.appendChild(style)
    const caption = document.createElement("div")
    caption.id = "demo-caption"
    caption.textContent = sessionStorage.getItem("demo-caption") || ""
    const cursor = document.createElement("div")
    cursor.id = "demo-cursor"
    document.body.append(caption, cursor)
    addEventListener("mousemove", (event) => { cursor.style.left = `${event.clientX}px`; cursor.style.top = `${event.clientY}px` }, true)
    addEventListener("mousedown", () => cursor.classList.add("down"), true)
    addEventListener("mouseup", () => cursor.classList.remove("down"), true)
  }
  window.__caption = (text) => {
    sessionStorage.setItem("demo-caption", text)
    const caption = document.getElementById("demo-caption")
    if (caption) caption.textContent = text
  }
  if (document.readyState === "loading") addEventListener("DOMContentLoaded", install)
  else install()
})

const page = await context.newPage()
const pause = (ms) => page.waitForTimeout(ms)
const caption = async (text, ms = 2600) => {
  await page.evaluate((value) => window.__caption(value), text)
  await pause(ms)
}

async function point(locator) {
  await locator.scrollIntoViewIfNeeded()
  const box = await locator.boundingBox()
  await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2, { steps: 18 })
  await pause(250)
}
async function click(locator) {
  await point(locator)
  await locator.click()
  await pause(500)
}
async function type(locator, text) {
  await click(locator)
  await locator.pressSequentially(text, { delay: 55 })
  await pause(300)
}
async function choose(locator, value) {
  await point(locator)
  await locator.selectOption(value)
  await pause(900)
}
async function scrollTo(y) {
  await page.evaluate((top) => window.scrollTo({ top, behavior: "smooth" }), y)
  await pause(1300)
}
async function scrollToText(text) {
  await page.evaluate((value) => {
    const heading = [...document.querySelectorAll("h2")].find((node) => node.textContent.startsWith(value))
    window.scrollTo({ top: heading.getBoundingClientRect().top + window.scrollY - 70, behavior: "smooth" })
  }, text)
  await pause(1400)
}

// 1. Sign in
await page.goto(BASE)
await page.getByLabel("Email").waitFor()
await page.mouse.move(640, 300)
await caption("ACME HR: employee pay for 10,000 people in 10 countries", 3200)
await caption("The HR manager signs in. The session is an HTTP-only cookie.", 1200)
await type(page.getByLabel("Email"), "hr@acme.test")
await type(page.getByLabel("Password"), "password123")
await click(page.getByRole("button", { name: "Sign in" }))
await page.getByRole("heading", { name: "Employees" }).waitFor()

// 2. Employee list
await caption("All 10,000 employees, 25 to a page. Pay is shown as contracted and as annualized base pay.", 3600)
await caption("Search matches name, email, or employee code anywhere in the text.", 800)
await type(page.getByLabel("Search"), "hopper")
await pause(1800)
await page.getByLabel("Search").fill("")
await pause(800)
await caption("Filter by country, department, and designation.", 800)
await choose(page.getByLabel("Country"), "IN")
await choose(page.getByLabel("Department"), { label: "Finance" })
await caption("Salary sort first needs one currency. Rupees and dollars are never ranked in one list.", 900)
await choose(page.getByLabel("Salary sort"), "-annual_amount")
await pause(1800)
await choose(page.getByLabel("Currency"), "INR")
await choose(page.getByLabel("Salary sort"), "-annual_amount")
await caption("India, Finance, highest annualized INR pay first.", 2600)

// 3. Employee detail, revision, history
const first = page.locator("tbody tr").first().getByRole("link")
await caption("Open an employee to see their pay history.", 600)
await click(first)
await page.getByRole("heading", { name: "Compensation history" }).waitFor()
await caption("Each pay change is a new row with its own date window. Old rows are never overwritten.", 3600)
await caption("Record a raise from 1 January 2027: a monthly rate this time.", 600)
await type(page.getByLabel("Amount"), "1250000")
await choose(page.getByLabel("Pay frequency"), "monthly")
await point(page.getByLabel("Effective on"))
await page.getByLabel("Effective on").fill("2027-01-01")
await pause(700)
await click(page.getByRole("button", { name: "Revise pay" }))
await page.getByRole("cell", { name: "Revised pay" }).waitFor()
await caption("The old window now ends on 2027-01-01. Monthly pay is annualized ×12 by the database.", 3800)
await scrollToText("Change history")
await caption("The change history records who made the change, when, and the new figures.", 3400)

// 4. Edit person
await scrollTo(0)
await caption("Identity and employment status are edited separately from pay.", 600)
await click(page.getByRole("link", { name: "Edit person" }))
await page.getByLabel("Designation").waitFor()
await pause(800)
await choose(page.getByLabel("Designation"), { label: "Manager" })
await caption("Promote to Manager. The employee code cannot change.", 1200)
await click(page.getByRole("button", { name: "Save changes" }))
await page.getByRole("cell", { name: "Updated person" }).waitFor()
await scrollToText("Change history")
await caption("The edit is logged with the before and after values.", 3200)

// 5. Add employee
await scrollTo(0)
await click(page.getByRole("link", { name: "Employees", exact: true }))
await caption("Add a new hire.", 600)
await click(page.getByRole("link", { name: "Add employee" }))
await page.getByRole("button", { name: "Save employee" }).waitFor()
await click(page.getByRole("button", { name: "Save employee" }))
await caption("The form checks the same rules as the API before sending anything.", 2600)
await scrollTo(0)
await type(page.getByLabel("Employee code"), "ACME-020100")
await type(page.getByLabel("First name"), "Priya")
await type(page.getByLabel("Last name"), "Sharma")
await type(page.getByLabel("Email"), "priya.sharma@acme.test")
await choose(page.getByLabel("Department"), { label: "Engineering" })
await choose(page.getByLabel("Designation"), { label: "Senior Engineer" })
await choose(page.getByLabel("Country"), "IN")
await point(page.getByLabel("Date joined"))
await page.getByLabel("Date joined").fill("2026-12-01")
await click(page.getByLabel("Add starting pay now"))
await caption("Country and pay currency are independent. Hourly pay stores its own hours.", 600)
await type(page.getByLabel("Amount"), "2400")
await choose(page.getByLabel("Currency"), "INR")
await choose(page.getByLabel("Pay frequency"), "hourly")
await point(page.getByLabel("Effective on"))
await page.getByLabel("Effective on").fill("2026-12-01")
await pause(600)
await click(page.getByRole("button", { name: "Save employee" }))
await page.getByRole("heading", { name: "Compensation history" }).waitFor()
await caption("2,400 INR an hour at 40 hours × 52 weeks: 4,992,000 INR a year.", 3600)

// 6. CSV import
await click(page.getByRole("link", { name: "Employees", exact: true }))
await caption("Bulk changes come from a spreadsheet.", 600)
await click(page.getByRole("link", { name: "Import CSV" }))
await page.getByLabel("CSV file").waitFor()
await caption("Every row is validated. Good rows are saved; bad rows are reported, not guessed.", 1400)
await point(page.getByLabel("CSV file"))
await page.getByLabel("CSV file").setInputFiles(csvPath)
await pause(900)
await click(page.getByRole("button", { name: "Import" }))
await page.getByRole("status").waitFor()
await caption("2 created, 1 failed: an unknown department and currency, with the row number to fix.", 4200)

// 7. Report
await click(page.getByRole("link", { name: "Report" }))
await page.getByRole("heading", { name: "By currency" }).waitFor()
await caption("The report never adds rupees to dollars. Each currency has its own total, average, and median.", 4200)
await scrollToText("Reporting currency")
await caption("One USD figure exists only as a labeled conversion: the rate date and anyone skipped are shown.", 4600)
await scrollToText("By country")
await caption("By country and department, split by pay currency.", 3000)
await scrollToText("By designation")
await caption("And by designation.", 2600)
await scrollTo(0)
await caption("Reports are as of a date. The raise recorded for 2027 is not counted today…", 2800)
const inrTotal = () => page.locator("tbody tr", { hasText: /^INR/ }).first().locator("td").nth(2)
await point(inrTotal())
await pause(1400)
await point(page.getByLabel("As of"))
await page.getByLabel("As of").fill("2027-01-15")
await pause(1600)
await point(inrTotal())
await caption("…but it is from 15 January 2027. History is kept, so any past date can be reproduced.", 4200)
await caption("Built with Rails, PostgreSQL, and React. Thanks for watching.", 3200)
await page.evaluate(() => window.__caption(""))
await pause(800)

const video = page.video()
await context.close()
await browser.close()
console.log(await video.path())
