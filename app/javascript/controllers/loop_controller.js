import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static values = { length: Number };

  connect() {
    if (!window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
      this.observer = new IntersectionObserver(this.startWhenSeen);
      this.observer.observe(this.element);
    }
  }

  disconnect() {
    this.observer?.disconnect();
    clearTimeout(this.endTimer);
    clearTimeout(this.restartTimer);
  }

  startWhenSeen = ([entry]) => {
    if (entry.isIntersecting) {
      this.observer.disconnect();
      this.restart();
    }
  };

  schedule() {
    this.endTimer = setTimeout(() => {
      this.element.classList.add("is-ending");
    }, this.lengthValue - 600);
    this.restartTimer = setTimeout(this.restart, this.lengthValue);
  }

  restart = () => {
    this.element.classList.remove("is-playing", "is-ending");
    this.element.getBoundingClientRect();
    this.element.classList.add("is-playing");
    this.schedule();
  };
}
