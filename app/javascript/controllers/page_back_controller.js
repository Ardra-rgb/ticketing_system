import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { fallbackUrl: String }

  go() {
    if (window.history.length > 1) {
      // Browser history restores the prior page and its state instead of routing to a fixed page.
      window.history.back()
    } else {
      window.location.assign(this.fallbackUrlValue)
    }
  }
}
