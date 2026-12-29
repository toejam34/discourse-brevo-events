import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";
import { i18n } from "discourse-i18n";

export default class AdminPluginsShowDiscourseBrevoEventsFiguresRoute extends DiscourseRoute {
  model() {
    return ajax("/admin/plugins/discourse-brevo-events/figures.json", {
      data: { days: 7, timezone: moment.tz.guess() },
    });
  }

  titleToken() {
    return i18n("brevo_events.figures.title");
  }
}
