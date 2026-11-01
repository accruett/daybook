import { Controller } from "@hotwired/stimulus";
import "bootstrap";

export default class extends Controller {
  static targets = [
    "thread", "messages", "message", "template", "divider", "input", "conversation", "send",
    "loaded",
  ];

  disconnect() {
    this.untrack();
  }

  track() {
    this.fit();
    window.visualViewport.addEventListener("resize", this.fit);
    window.visualViewport.addEventListener("scroll", this.fit);
  }

  untrack() {
    window.visualViewport.removeEventListener("resize", this.fit);
    window.visualViewport.removeEventListener("scroll", this.fit);
    this.element.style.removeProperty("--agent-viewport-top");
    this.element.style.removeProperty("--agent-viewport-height");
  }

  fit = () => {
    const viewport = window.visualViewport;
    this.element.style.setProperty("--agent-viewport-top", `${viewport.offsetTop}px`);
    this.element.style.setProperty("--agent-viewport-height", `${viewport.height}px`);
  };

  loadedTargetConnected() {
    window.bootstrap.Offcanvas.getOrCreateInstance(this.element).show();
  }

  close(event) {
    event.preventDefault();
    const url = new URL(event.currentTarget.href);
    this.element.addEventListener("hidden.bs.offcanvas", () => {
      if (url.pathname !== window.location.pathname) {
        window.Turbo.visit(url);
      }
    }, { once: true });
    window.bootstrap.Offcanvas.getOrCreateInstance(this.element).hide();
  }

  prefill(event) {
    const text = event.relatedTarget?.dataset.agentText;
    if (text && this.hasInputTarget) {
      this.inputTarget.value = text;
    }
  }

  focus() {
    if (this.hasInputTarget) {
      this.resize();
      this.inputTarget.focus();
    }
  }

  send() {
    if (!this.conversationTarget.value && this.messagesTarget.childElementCount > 0) {
      this.messagesTarget.append(this.dividerTarget.content.firstElementChild.cloneNode(true));
    }
    const bubble = this.templateTarget.content.firstElementChild.cloneNode(true);
    bubble.textContent = this.inputTarget.value;
    this.messagesTarget.append(bubble);
    this.inputTarget.value = "";
    this.inputTarget.style.height = "";
  }

  submit(event) {
    if (event.shiftKey || !window.matchMedia("(min-width: 576px)").matches) {
      return;
    }
    event.preventDefault();
    if (!this.sendTarget.disabled) {
      event.target.form.requestSubmit(this.sendTarget);
    }
  }

  suggest({ params: { text } }) {
    this.inputTarget.value = text;
    this.resize();
    this.inputTarget.focus();
  }

  resize() {
    this.inputTarget.style.height = "auto";
    const border = this.inputTarget.offsetHeight - this.inputTarget.clientHeight;
    this.inputTarget.style.height = `${this.inputTarget.scrollHeight + border}px`;
  }

  messageTargetConnected() {
    this.threadTarget.scrollTop = this.threadTarget.scrollHeight;
  }

  inputTargetConnected(input) {
    if (this.element.classList.contains("show")) {
      input.focus();
    }
  }

  clear() {
    this.messagesTarget.replaceChildren();
    if (this.hasInputTarget) {
      this.inputTarget.form.reset();
      this.inputTarget.style.height = "";
    }
    if (this.hasConversationTarget) {
      this.conversationTarget.value = "";
      this.inputTarget.placeholder = this.inputTarget.dataset.newPlaceholder;
    }
  }
}
