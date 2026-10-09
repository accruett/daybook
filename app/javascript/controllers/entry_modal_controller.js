import { Controller } from "@hotwired/stimulus";
import "bootstrap";

export default class extends Controller {
  static targets = ["frame"];

  connect() {
    this.modal = window.bootstrap.Modal.getOrCreateInstance(this.element);
    this.element.addEventListener("hidden.bs.modal", this.clear);
  }

  disconnect() {
    this.element.removeEventListener("hidden.bs.modal", this.clear);
    this.modal.dispose();
  }

  open() {
    this.modal.show();
  }

  clear = () => {
    this.frameTarget.removeAttribute("src");
    this.frameTarget.replaceChildren();
  };
}
