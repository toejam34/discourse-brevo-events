import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import DButton from "discourse/ui-kit/d-button";
import { i18n } from "discourse-i18n";

function formatTime(time) {
  return moment(time).format("D MMM YYYY, HH:mm");
}

export default class BrevoImport extends Component {
  @tracked preview = null;
  @tracked imported = null;
  @tracked loading = false;

  file = null;

  get found() {
    const { total, from, to, counts } = this.preview;
    const list = Object.entries(counts)
      .map(
        ([name, count]) =>
          `${i18n(`brevo_events.figures.columns.${name}`)} ${count}`
      )
      .join(", ");

    return i18n("brevo_events.figures.import.found", {
      count: total,
      from: formatTime(from),
      to: formatTime(to),
      list,
    });
  }

  get unreadable() {
    return i18n("brevo_events.figures.import.unreadable", {
      count: this.preview.unreadable,
    });
  }

  get overLimit() {
    return i18n("brevo_events.figures.import.over_limit", {
      members: this.preview.over_limit.join(", "),
    });
  }

  get done() {
    return i18n("brevo_events.figures.import.done", { count: this.imported });
  }

  async send(preview) {
    const data = new FormData();
    data.append("file", this.file);
    data.append("preview", preview);
    data.append("timezone", moment.tz.guess());
    this.loading = true;

    try {
      return await ajax("/admin/plugins/discourse-brevo-events/import.json", {
        type: "POST",
        data,
        processData: false,
        contentType: false,
      });
    } catch (error) {
      popupAjaxError(error);
    } finally {
      this.loading = false;
    }
  }

  @action
  async choose(event) {
    this.file = event.target.files[0];
    this.preview = null;
    this.imported = null;

    if (this.file) {
      this.preview = await this.send(true);
    }
  }

  @action
  async import() {
    const result = await this.send(false);

    if (result) {
      this.preview = null;
      this.imported = result.total;
      this.args.onImport();
    }
  }

  <template>
    <div class="brevo-figures__import">
      <h3>{{i18n "brevo_events.figures.import.title"}}</h3>
      <p>{{i18n "brevo_events.figures.import.help"}}</p>
      <label for="brevo-import-file">
        {{i18n "brevo_events.figures.import.file"}}
      </label>
      <input
        accept=".csv,text/csv"
        disabled={{this.loading}}
        id="brevo-import-file"
        type="file"
        {{on "change" this.choose}}
      />

      <div aria-live="polite">
        {{#if this.preview}}
          {{#if this.preview.total}}
            <p class="brevo-figures__found">{{this.found}}</p>
          {{else}}
            <p>{{i18n "brevo_events.figures.import.nothing"}}</p>
          {{/if}}
          {{#if this.preview.unreadable}}
            <p>{{this.unreadable}}</p>
          {{/if}}
          {{#if this.preview.over_limit.length}}
            <p class="brevo-figures__over-limit">{{this.overLimit}}</p>
          {{/if}}
          {{#if this.preview.total}}
            <DButton
              class="btn-primary brevo-figures__confirm"
              @action={{this.import}}
              @disabled={{this.loading}}
              @label="brevo_events.figures.import.confirm"
            />
          {{/if}}
        {{else if this.imported}}
          <p class="brevo-figures__imported">{{this.done}}</p>
        {{/if}}
      </div>
    </div>
  </template>
}
