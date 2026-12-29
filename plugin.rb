# frozen_string_literal: true

# name: discourse-brevo-events
# about: Records bounces, blocks and unsubscribes that Brevo reports for the forum's emails, and compares the figures
# version: 0.2.0
# authors: TurboRenault
# url: https://github.com/toejam34/discourse-brevo-events
# required_version: 2027.1.0-latest

enabled_site_setting :brevo_events_enabled

add_admin_route "brevo_events.title", "discourse-brevo-events", use_new_show_route: true

register_asset "stylesheets/brevo-events.scss"
register_svg_icon "envelope"

module ::DiscourseBrevoEvents
  PLUGIN_NAME = "discourse-brevo-events"
end

require_relative "lib/discourse_brevo_events/engine"

after_initialize do
  require_relative "lib/discourse_brevo_events/email_logs_controller_extension"

  reloadable_patch do
    ::Admin::EmailLogsController.prepend(DiscourseBrevoEvents::EmailLogsControllerExtension)
  end

  on(:user_destroyed) { |user| DiscourseBrevoEvents::Event.where(user_id: user.id).delete_all }

  on(:merging_users) do |source_user, target_user|
    DiscourseBrevoEvents::Event.where(user_id: source_user.id).update_all(user_id: target_user.id)
  end
end
