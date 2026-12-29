# frozen_string_literal: true

module DiscourseBrevoEvents
  # Daily totals from the forum's own email log next to those Brevo reported.
  class Figures
    MAX_PROBLEMS = 100

    def initialize(days:, timezone:)
      @zone = ActiveSupport::TimeZone[timezone.to_s] || Time.zone
      @days = days
    end

    def as_json(*)
      { first_event_at: Event.minimum(:occurred_at), days: rows, problems: problems }
    end

    private

    def today
      @today ||= @zone.today
    end

    def from
      @from ||= @zone.local(today.year, today.month, today.day) - (@days - 1).days
    end

    def day_of(column)
      "((#{column} AT TIME ZONE 'UTC') AT TIME ZONE #{ActiveRecord::Base.connection.quote(@zone.tzinfo.name)})::date"
    end

    def rows
      forum = EmailLog.where(created_at: from..).group(day_of("created_at")).count
      brevo =
        Event
          .where(occurred_at: from..)
          .group(day_of("occurred_at"), :event)
          .count("DISTINCT (message_id, email)")

      (0...@days).map do |ago|
        date = today - ago
        counts = Event::KEPT.index_with { |name| brevo[[date, name]].to_i }
        counts.merge("date" => date.iso8601, "forum_sent" => forum[date].to_i)
      end
    end

    def problems
      Event
        .problems
        .includes(:user)
        .where(occurred_at: from..)
        .order(occurred_at: :desc, id: :desc)
        .limit(MAX_PROBLEMS)
        .map do |event|
          {
            id: event.id,
            event: event.event,
            email: event.email,
            username: event.user&.username,
            user_id: event.user&.id,
            subject: event.subject,
            reason: event.reason,
            occurred_at: event.occurred_at,
          }
        end
    end
  end
end
