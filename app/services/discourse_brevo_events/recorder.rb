# frozen_string_literal: true

module DiscourseBrevoEvents
  # Stores one event from Brevo and passes on what the forum needs to know.
  class Recorder
    def self.record(payload)
      new(payload).record
    end

    def initialize(payload)
      @name = payload["event"].to_s
      @email = payload["email"].to_s.strip.downcase
      @message_id = Email::MessageIdService.message_id_clean(payload["message-id"].to_s).to_s
      @subject = payload["subject"].to_s.presence
      @reason = payload["reason"].to_s.presence
      @seconds = payload["ts_event"].presence || payload["ts"]
    end

    def record
      return if Event::KEPT.exclude?(@name) || @email.blank?

      Event.transaction do
        next if !store

        bounce
        opt_out if Event::OPT_OUTS.include?(@name)
      end
    end

    # The email this event would mark as bounced, and what it would add to the
    # member's bounce score. Nil when there's nothing left to do.
    def pending_bounce
      return if Event::BOUNCES.exclude?(@name) || @message_id.blank?

      email_log =
        EmailLog
          .where(message_id: @message_id, bounced: false)
          .where("LOWER(to_address) = ?", @email)
          .first
      return if email_log&.user&.email.blank?

      score = @name == "soft_bounce" ? SiteSetting.soft_bounce_score : SiteSetting.hard_bounce_score
      { email_log: email_log, score: score }
    end

    private

    def user
      return @user if defined?(@user)
      @user = User.find_by_email(@email)
    end

    # False when this event was already stored.
    def store
      Event
        .insert_all(
          [
            {
              event: @name,
              email: @email.first(513),
              message_id: @message_id.first(1000),
              user_id: user&.id,
              subject: @subject&.first(500),
              reason: @reason&.first(1000),
              occurred_at: occurred_at,
              created_at: Time.zone.now,
            },
          ],
          returning: :id,
        )
        .rows
        .any?
    end

    def occurred_at
      seconds = @seconds.to_i
      seconds.positive? ? Time.zone.at(seconds) : Time.zone.now
    end

    # The same steps as Discourse takes for the mail services it knows, but one
    # email never counts twice, however often Brevo retries it.
    def bounce
      return if (pending = pending_bounce).nil?

      email_log = pending[:email_log]
      email_log.update_columns(bounced: true, bounce_error_code: error_code)
      Email::Receiver.update_bounce_score(email_log.user.email, pending[:score])
    end

    def error_code
      @reason.to_s[/\b[45]\.\d{1,3}\.\d{1,3}\b/]
    end

    def opt_out
      return if !SiteSetting.brevo_events_unsubscribe_turns_off_digests
      return if !user&.user_option&.email_digests

      user.user_option.update!(email_digests: false)
      StaffActionLogger.new(Discourse.system_user).log_custom(
        "brevo_digests_off",
        { subject: user.username, brevo_event: @name },
      )
    end
  end
end
