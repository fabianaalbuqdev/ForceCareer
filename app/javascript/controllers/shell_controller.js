import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["skip", "open", "dismiss", "workspace", "theme", "collapse"]

  connect() {
    this.media = matchMedia("(max-width: 899px)")
    this.resize()
    this.reflectTheme()
    this.reflectMenu()
  }

  theme() {
    const root = document.documentElement
    const next = root.dataset.theme === "light" ? "dark" : "light"
    root.dataset.theme = next
    try { localStorage.setItem("fabi_force_theme", next) } catch {}
    this.reflectTheme()
  }

  reflectTheme() {
    this.themeTargets.forEach(button => button.setAttribute("aria-pressed", document.documentElement.dataset.theme === "light"))
  }

  collapse() {
    document.documentElement.classList.toggle("compact")
    this.reflectMenu()
  }

  reflectMenu() {
    const compact = document.documentElement.classList.contains("compact")
    this.collapseTarget.setAttribute("aria-expanded", !compact)
    this.collapseTarget.setAttribute("aria-label", compact ? "Expandir menu" : "Recolher menu")
  }

  resize() {
    if (!this.media.matches) this.close()
  }

  open() {
    this.element.classList.add("opened")
    this.workspaceTarget.inert = true
    this.skipTarget.inert = true
    this.openTarget.setAttribute("aria-expanded", true)
    this.dismissTarget.focus()
  }

  close() {
    if (!this.element.classList.contains("opened")) return
    this.element.classList.remove("opened")
    this.workspaceTarget.inert = false
    this.skipTarget.inert = false
    this.openTarget.setAttribute("aria-expanded", false)
    this.openTarget.focus()
  }
}
