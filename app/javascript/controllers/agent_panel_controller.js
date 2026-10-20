import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["thread", "messages", "message", "template", "input"];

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
    const bubble = this.templateTarget.content.firstElementChild.cloneNode(true);
    bubble.textContent = this.inputTarget.value;
    this.messagesTarget.append(bubble);
  }

  submit(event) {
    if (event.shiftKey || !window.matchMedia("(min-width: 576px)").matches) {
      return;
    }
    event.preventDefault();
    event.target.form.requestSubmit();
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
  }
}
