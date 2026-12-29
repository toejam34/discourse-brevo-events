# frozen_string_literal: true

module DiscourseBrevoEvents
  class WebhooksController < ::WebhooksController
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
      given = request.authorization.to_s[/\ABearer (.+)\z/, 1] || params[:token]
      expected.present? && given.is_a?(String) &&
        ActiveSupport::SecurityUtils.secure_compare(given, expected)
    end
  end
end
