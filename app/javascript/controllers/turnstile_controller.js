import { Controller } from "@hotwired/stimulus";

const SCRIPT_URL = "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit";

let scriptLoaded;

function loadScript() {
  scriptLoaded ||= new Promise((resolve, reject) => {
    const script = document.createElement("script");
    script.src = SCRIPT_URL;
    script.async = true;
    script.onload = resolve;
    script.onerror = () => {
      script.remove();
      scriptLoaded = undefined;
      reject();
    };
    document.head.append(script);
  });
  return scriptLoaded;
}

export default class extends Controller {
  static targets = ["widget", "error"];
  static values = { siteKey: String };

  async connect() {
    try {
      await loadScript();
    } catch {
      this.errorTarget.classList.remove("d-none");
      return;
    }
    if (!this.element.isConnected) return;

    this.widgetTarget.replaceChildren();
    this.widgetId = window.turnstile.render(this.widgetTarget, {
      sitekey: this.siteKeyValue,
      theme: "auto",
      size: "flexible",
    });
  }

  disconnect() {
    if (this.widgetId !== undefined) window.turnstile.remove(this.widgetId);
  }
}
