import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static values = { id: Number };

  dismiss() {
    const saved = document.cookie
      .split("; ")
      .find((cookie) => cookie.startsWith("dismissed_announcements="));
    const ids = saved ? saved.split("=")[1].split(",") : [];
    ids.push(this.idValue);

    const maxAge = 60 * 60 * 24 * 365;
    document.cookie = `dismissed_announcements=${ids.join(",")}; path=/; max-age=${maxAge}; samesite=lax`;
  }
}
