import { Controller } from "@hotwired/stimulus"
import Swal from "sweetalert2"

// Popup de confirmation avant la distribution des récompenses mensuelles :
// affiche la liste des joueurs sélectionnés (rendue côté serveur dans un <template>)
// puis soumet le formulaire si l'admin confirme.
export default class extends Controller {
  static targets = ["list", "form"]
  static values = {
    title: { type: String, default: "Distribuer les récompenses ?" },
    empty: { type: Boolean, default: false }
  }

  async confirm(event) {
    event.preventDefault()
    const button = event.currentTarget

    const result = await Swal.fire({
      title: this.titleValue,
      html: this.listTarget.innerHTML,
      icon: this.emptyValue ? "info" : "question",
      width: 640,
      showConfirmButton: !this.emptyValue,
      showCancelButton: true,
      confirmButtonText: "Distribuer",
      cancelButtonText: this.emptyValue ? "Fermer" : "Annuler",
      background: "#1f1f1f",
      color: "#f5f5f5",
      iconColor: "#f97316",
      customClass: {
        popup: "swal-admin-popup",
        title: "swal-admin-title",
        htmlContainer: "swal-admin-text",
        confirmButton: "swal-admin-confirm swal-admin-confirm--accent",
        cancelButton: "swal-admin-cancel",
        actions: "swal-admin-actions"
      },
      buttonsStyling: false
    })

    if (result.isConfirmed) {
      if (button) button.disabled = true
      this.formTarget.requestSubmit()
    }
  }
}
