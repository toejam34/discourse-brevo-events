# frozen_string_literal: true

module DiscourseBrevoEvents
  # Discourse's own webhooks controller has no requires_plugin, so the action checks the setting.
  # rubocop:disable Discourse/Plugins/CallRequiresPlugin
  class ReportsController < ::WebhooksController
    def brevo
      return head :not_found if !SiteSetting.brevo_events_enabled
      return signature_failure if !valid_token?

      events = params["_json"] || [params]
      events.each { |event| Recorder.record(event) if event.respond_to?(:key?) }

      success
    end

    private

    # Brevo can send the token as a header. Otherwise it is part of the address.
    def valid_token?
      expected = SiteSetting.brevo_events_token
      return false if expected.blank?

      header = request.authorization.to_s.delete_prefix("Bearer ")
      given = header.presence || params[:token].to_s
      ActiveSupport::SecurityUtils.secure_compare(given, expected)
    end
  end
  # rubocop:enable Discourse/Plugins/CallRequiresPlugin
end
