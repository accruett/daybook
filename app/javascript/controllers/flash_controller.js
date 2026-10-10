import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["toast"];

  toastTargetConnected(toast) {
    requestAnimationFrame(() => document.getElementById("toasts").append(toast));
  }
}
