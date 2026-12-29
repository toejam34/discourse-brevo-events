# frozen_string_literal: true

module DiscourseBrevoEvents
  # Discourse shows a bounce by opening the returned email. Brevo keeps that
  # email and reports only the reason, so show Brevo's report instead.
  module EmailLogsControllerExtension
    def incoming_from_bounced
      event = brevo_bounce if SiteSetting.brevo_events_enabled
      return super if event.nil?

      render json: {
               error: I18n.t("brevo_events.bounce.#{event.event}"),
               error_description: event.reason,
               headers: <<~TEXT.strip,
                 To: #{event.email}
                 Date: #{event.occurred_at.rfc2822}
                 Message-ID: <#{event.message_id}>
               TEXT
               subject: event.subject,
               body: event.reason.presence || I18n.t("brevo_events.bounce.no_reason"),
             }
    end

    private

    def brevo_bounce
      email_log = EmailLog.find_by(id: params[:id].to_i, bounced: true)
      return if email_log&.message_id.blank?

      Event
        .where(
          event: Event::BOUNCES,
          message_id: email_log.message_id,
          email: email_log.to_address.downcase,
        )
        .order(:occurred_at)
        .last
    end
  end
end
