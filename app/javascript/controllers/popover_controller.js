import { Controller } from "@hotwired/stimulus";
import "bootstrap";

export default class extends Controller {
  connect() {
    this.popover = window.bootstrap.Popover.getOrCreateInstance(this.element);
  }

  disconnect() {
    this.popover.dispose();
  }
}
