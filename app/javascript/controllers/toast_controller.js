import { Controller } from "@hotwired/stimulus";
import "bootstrap";

export default class extends Controller {
  connect() {
    this.element.addEventListener("hidden.bs.toast", this.remove);
    window.bootstrap.Toast.getOrCreateInstance(this.element).show();
  }

  disconnect() {
    this.element.removeEventListener("hidden.bs.toast", this.remove);
    window.bootstrap.Toast.getInstance(this.element)?.dispose();
  }

  remove = () => {
    this.element.remove();
  };
}
