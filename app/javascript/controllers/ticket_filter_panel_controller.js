import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  syncOpenState() {
    const field = this.element.querySelector('input[name="filters_open"]')
    if (field) field.value = this.element.open ? "1" : ""
  }

  preserveOpenState(event) {
    const url = new URL(event.currentTarget.href)
    const filterPanel = document.querySelector(".ticket-filters")

    if (filterPanel?.open) {
      url.searchParams.set("filters_open", "1")
    } else {
      url.searchParams.delete("filters_open")
    }

    event.currentTarget.href = url.toString()
  }
}
