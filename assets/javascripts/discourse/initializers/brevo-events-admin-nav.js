import { withPluginApi } from "discourse/lib/plugin-api";

const PLUGIN_ID = "discourse-brevo-events";

export default {
  name: "brevo-events-admin-nav",

  initialize(container) {
    const currentUser = container.lookup("service:current-user");
    if (!currentUser?.admin) {
      return;
    }

    withPluginApi((api) => {
      api.setAdminPluginIcon(PLUGIN_ID, "envelope");
      api.addAdminPluginConfigurationNav(PLUGIN_ID, [
        {
          label: "brevo_events.figures.title",
          route: "adminPlugins.show.discourse-brevo-events-figures",
          description: "brevo_events.figures.nav_description",
        },
      ]);
    });
  },
};
