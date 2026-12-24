import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  showAssignedConflict(event) {
    event.preventDefault()
    window.alert(
      "Since the Unassigned Tickets filter is applied, Assigned to Me won't show tickets. Clear or change the assignment filter first."
    )
  }
}
