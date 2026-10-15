import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["icon", "option"];

  choose({ params: { choice, icon } }) {
    const maxAge = choice == "system" ? 0 : 60 * 60 * 24 * 365;
    document.cookie = `theme=${choice}; path=/; max-age=${maxAge}; samesite=lax`;
    document.documentElement.dataset.themeChoice = choice;
    this.dispatch("change");

    this.iconTarget.className = `bi ${icon}`;
    this.optionTargets.forEach((option) => {
      option.setAttribute("aria-checked", option.dataset.themeChoiceParam == choice);
    });
  }
}
