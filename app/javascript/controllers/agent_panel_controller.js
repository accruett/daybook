import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = [
    "thread", "messages", "message", "template", "divider", "input", "conversation", "send",
  ];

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
