import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["item"];

  connect() {
    const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    this.carousel = new window.bootstrap.Carousel(this.element, {
      interval: 10000,
      pause: false,
      ride: reducedMotion ? false : "carousel",
    });
  }

  disconnect() {
    this.carousel.dispose();
  }

  play({ relatedTarget }) {
    relatedTarget.classList.add("is-playing");
  }

  stop({ from }) {
    this.itemTargets[from].classList.remove("is-playing");
  }
}
