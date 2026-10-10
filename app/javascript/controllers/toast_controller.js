import { Controller } from "@hotwired/stimulus";
import "bootstrap";

export default class extends Controller {
  connect() {
    this.element.addEventListener("hidden.bs.toast", this.remove);
    if (this.element.parentElement.id == "toasts" && !this.element.classList.contains("show")) {
      window.bootstrap.Toast.getOrCreateInstance(this.element).show();
    }
  }

  remove = () => {
    window.bootstrap.Toast.getInstance(this.element).dispose();
    this.element.remove();
  };
}
