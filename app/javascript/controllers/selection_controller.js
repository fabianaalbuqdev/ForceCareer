import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["item", "bar", "count", "minimum"]

  connect() { this.refresh() }

  select({ params: { kind } }) {
    if (kind === "score" && !this.minimumTarget.reportValidity()) return
    for (const box of this.itemTargets) {
      box.checked = kind === "all" || (kind === "favorite" && box.dataset.saved === "true") ||
        (kind === "score" && box.dataset.score !== undefined && Number(box.dataset.score) >= this.minimumTarget.valueAsNumber)
    }
    this.refresh()
  }

  refresh() {
    const count = this.itemTargets.filter(box => box.checked).length
    this.countTargets.forEach(label => label.textContent = count)
    this.barTargets.forEach(bar => bar.hidden = !count)
  }

  async copy({ currentTarget }) {
    const field = currentTarget.previousElementSibling
    try {
      await navigator.clipboard.writeText(field.value)
      currentTarget.textContent = "Copiado"
    } catch {
      field.select()
      currentTarget.textContent = "Use Ctrl+C para copiar"
    }
  }
}
