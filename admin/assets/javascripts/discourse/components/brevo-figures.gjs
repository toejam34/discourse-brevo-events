import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { fn } from "@ember/helper";
import { action } from "@ember/object";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import DButton from "discourse/ui-kit/d-button";
import DCopyButton from "discourse/ui-kit/d-copy-button";
import DPageSubheader from "discourse/ui-kit/d-page-subheader";
import dFormatDate from "discourse/ui-kit/helpers/d-format-date";
import { i18n } from "discourse-i18n";
import BrevoImport from "./brevo-import.gjs";

const COLUMNS = [
  "forum_sent",
  "request",
  "delivered",
  "deferred",
  "soft_bounce",
  "hard_bounce",
  "blocked",
  "invalid_email",
  "error",
  "unsubscribed",
  "spam",
];

const RANGES = [
  { days: 7, label: "brevo_events.figures.last_7" },
  { days: 30, label: "brevo_events.figures.last_30" },
];

function columnLabel(name) {
  return i18n(`brevo_events.figures.columns.${name}`);
}

export default class BrevoFigures extends Component {
  @tracked latest = null;
  @tracked days = 7;
  @tracked loading = false;

  get figures() {
    return this.latest ?? this.args.initial;
  }

  get ranges() {
    return RANGES.map((range) => ({
      ...range,
      selected: range.days === this.days,
    }));
  }

  get rows() {
    return this.figures.days.map((day) => ({
      date: moment(day.date).format("ddd D MMM"),
      cells: COLUMNS.map((name) => day[name]),
    }));
  }

  get totals() {
    return COLUMNS.map((name) =>
      this.figures.days.reduce((sum, day) => sum + day[name], 0)
    );
  }

  get since() {
    return i18n("brevo_events.figures.since", {
      date: moment(this.figures.first_event_at).format("D MMM YYYY, HH:mm"),
    });
  }

  @action
  async load(days) {
    this.loading = true;

    try {
      this.latest = await ajax(
        "/admin/plugins/discourse-brevo-events/figures.json",
        { data: { days, timezone: moment.tz.guess() } }
      );
      this.days = days;
    } catch (error) {
      popupAjaxError(error);
    } finally {
      this.loading = false;
    }
  }

  <template>
    <section class="admin-detail brevo-figures">
      <DPageSubheader
        @descriptionLabel={{i18n "brevo_events.figures.description"}}
        @titleLabel={{i18n "brevo_events.figures.title"}}
      />

      <p class="brevo-figures__since">
        {{#if this.figures.first_event_at}}
          {{this.since}}
        {{else}}
          {{i18n "brevo_events.figures.none_yet"}}
        {{/if}}
      </p>

      <div class="brevo-figures__webhook">
        <label for="brevo-webhook-url">
          {{i18n "brevo_events.figures.webhook"}}
        </label>
        <div class="brevo-figures__webhook-row">
          <input
            id="brevo-webhook-url"
            readonly
            type="text"
            value={{this.figures.webhook_url}}
          />
          <DCopyButton
            @translatedLabel={{i18n "brevo_events.figures.copy"}}
            @translatedLabelAfterCopy={{i18n "brevo_events.figures.copied"}}
            @value={{this.figures.webhook_url}}
          />
        </div>
        <p>{{i18n "brevo_events.figures.webhook_help"}}</p>
      </div>

      <div
        aria-label={{i18n "brevo_events.figures.range"}}
        class="brevo-figures__ranges"
        role="group"
      >
        {{#each this.ranges as |range|}}
          <DButton
            aria-pressed={{if range.selected "true" "false"}}
            class={{if range.selected "btn-primary" "btn-default"}}
            @action={{fn this.load range.days}}
            @disabled={{this.loading}}
            @label={{range.label}}
          />
        {{/each}}
      </div>

      <div class="brevo-figures__scroll">
        <table class="brevo-figures__days">
          <thead>
            <tr>
              <th scope="col">{{columnLabel "date"}}</th>
              {{#each COLUMNS as |name|}}
                <th scope="col">{{columnLabel name}}</th>
              {{/each}}
            </tr>
          </thead>
          <tbody>
            {{#each this.rows as |row|}}
              <tr>
                <th scope="row">{{row.date}}</th>
                {{#each row.cells as |cell|}}
                  <td>{{cell}}</td>
                {{/each}}
              </tr>
            {{/each}}
          </tbody>
          <tfoot>
            <tr>
              <th scope="row">{{i18n "brevo_events.figures.total"}}</th>
              {{#each this.totals as |total|}}
                <td>{{total}}</td>
              {{/each}}
            </tr>
          </tfoot>
        </table>
      </div>

      <h3>{{i18n "brevo_events.figures.problems"}}</h3>
      {{#if this.figures.problems.length}}
        <p>{{i18n "brevo_events.figures.problems_help"}}</p>
        <div class="brevo-figures__scroll">
          <table class="brevo-figures__problems">
            <thead>
              <tr>
                <th scope="col">{{columnLabel "when"}}</th>
                <th scope="col">{{columnLabel "event"}}</th>
                <th scope="col">{{columnLabel "member"}}</th>
                <th scope="col">{{columnLabel "reason"}}</th>
              </tr>
            </thead>
            <tbody>
              {{#each this.figures.problems key="id" as |problem|}}
                <tr>
                  <td>{{dFormatDate problem.occurred_at}}</td>
                  <td>{{columnLabel problem.event}}</td>
                  <td>
                    {{#if problem.username}}
                      <a
                        href="/admin/users/{{problem.user_id}}/{{problem.username}}"
                      >{{problem.username}}</a>
                    {{/if}}
                    <div class="brevo-figures__email">{{problem.email}}</div>
                  </td>
                  <td>{{problem.reason}}</td>
                </tr>
              {{/each}}
            </tbody>
          </table>
        </div>
      {{else}}
        <p>{{i18n "brevo_events.figures.no_problems"}}</p>
      {{/if}}

      <BrevoImport @onImport={{fn this.load this.days}} />
    </section>
  </template>
}
