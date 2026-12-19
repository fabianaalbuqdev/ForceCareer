import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "status"]

  over(event) {
    event.preventDefault()
  }

  drop(event) {
    event.preventDefault()
    if (event.dataTransfer.files.length !== 1) {
      this.inputTarget.value = ""
      this.statusTarget.textContent = "Escolha um arquivo por vez."
      return
    }
    this.inputTarget.files = event.dataTransfer.files
    this.describe()
  }

  describe() {
    const file = this.inputTarget.files[0]
    this.statusTarget.textContent = file ? file.name + " · " + Math.ceil(file.size / 1000) + " KB" : ""
  }

  start() {
    this.statusTarget.textContent = "Enviando e processando localmente…"
  }

  finish() {
    this.describe()
  }
}
