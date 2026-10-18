import { Controller } from "@hotwired/stimulus";
import "bootstrap";

export default class extends Controller {
  static values = { open: Boolean };

  connect() {
    this.modal = window.bootstrap.Modal.getOrCreateInstance(this.element);
    this.element.addEventListener("hidden.bs.modal", this.clear);
    if (this.openValue) {
      this.modal.show();
    }
  }

  disconnect() {
    this.element.removeEventListener("hidden.bs.modal", this.clear);
    this.modal.dispose();
  }

  clear = () => {
    this.element.querySelectorAll("form").forEach((form) => form.reset());
    this.element.querySelectorAll(".is-invalid").forEach((field) => {
      field.classList.remove("is-invalid");
    });
    this.element.querySelectorAll(".invalid-feedback").forEach((error) => error.remove());
  };
}
