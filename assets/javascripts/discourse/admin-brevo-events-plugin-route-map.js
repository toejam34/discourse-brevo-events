export default {
  resource: "admin.adminPlugins.show",

  path: "/plugins",

  map() {
    this.route("discourse-brevo-events-figures", { path: "figures" });
  },
};
