import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static values = { text: String };

  async copy(event) {
    const button = event.currentTarget;
    await navigator.clipboard.writeText(this.textValue);
    button.textContent = "Copied";
  }
}
