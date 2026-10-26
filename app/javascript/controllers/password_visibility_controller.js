import { Controller } from "@hotwired/stimulus";

const HIDING_EVENTS = ["submit", "turbo:before-cache", "hidden.bs.modal"];

export default class extends Controller {
  static targets = ["input", "button"];

  connect() {
    this.hide = this.hide.bind(this);
    HIDING_EVENTS.forEach((name) => document.addEventListener(name, this.hide));
  }

  disconnect() {
    HIDING_EVENTS.forEach((name) => document.removeEventListener(name, this.hide));
  }

  toggle() {
    this.show(this.inputTarget.type === "password");
  }

  hide() {
    this.show(false);
  }

  show(visible) {
    this.inputTarget.type = visible ? "text" : "password";
    this.buttonTarget.setAttribute("aria-pressed", visible);
    this.buttonTarget.querySelector("i").className = visible
      ? "bi bi-eye-slash"
      : "bi bi-eye";
  }
}
