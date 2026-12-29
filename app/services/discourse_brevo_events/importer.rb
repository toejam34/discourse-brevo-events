# frozen_string_literal: true

require "csv"

module DiscourseBrevoEvents
  # Reads the CSV file from Brevo's transactional log, for the time before the
  # webhook. The file has no reasons for bounces.
  class Importer
    class InvalidFile < StandardError
    end

    COLUMNS = %w[st_text ts email mid].freeze
    EVENTS = {
      "sent" => "request",
      "delivered" => "delivered",
      "deferred" => "deferred",
      "soft bounce" => "soft_bounce",
      "hard bounce" => "hard_bounce",
      "blocked" => "blocked",
      "invalid email" => "invalid_email",
      "error" => "error",
      "complaint" => "spam",
      "spam" => "spam",
      "unsubscribed" => "unsubscribed",
    }.freeze
    # The file and the webhook can round the time of one event differently.
    SAME_EVENT = 1.minute
    DAY_FIRST = %r{\A(\d{1,2})[-/](\d{1,2})[-/](\d{4})[ T,]+(\d{1,2}):(\d{2})(?::(\d{2}))?}

    def initialize(content, timezone:)
      @content = content.dup.force_encoding(Encoding::UTF_8).scrub.delete_prefix("\uFEFF")
      @zone = ActiveSupport::TimeZone[timezone.to_s] || Time.zone
      @unreadable = 0
    end

    def preview
      times = fresh.map { |event| event[:occurred_at] }
      {
        counts: fresh.map { |event| event[:event] }.tally,
        total: fresh.size,
        known: events.size - fresh.size,
        unreadable: @unreadable,
        from: times.min,
        to: times.max,
        over_limit: over_limit,
      }
    end

    def import
      result = preview
      plain, others = fresh.partition { |event| Event::PROBLEMS.exclude?(event[:event]) }

      others.each { |event| Recorder.record(payload(event)) }
      plain.each_slice(1000) { |events| store(events) }

      result
    end

    private

    def events
      @events ||= table.filter_map { |row| read(row) }.sort_by { |event| event[:occurred_at] }
    end

    def table
      separator = @content.lines.first.to_s.count(";") > 3 ? ";" : ","
      table =
        CSV.parse(
          @content,
          headers: true,
          col_sep: separator,
          skip_blanks: true,
          header_converters: ->(name) { name.to_s.strip.downcase },
        )
      raise InvalidFile if (COLUMNS - table.headers.compact).any?
      table
    rescue CSV::MalformedCSVError
      raise InvalidFile
    end

    # Opens, clicks and the like are left out without a word.
    def read(row)
      name = EVENTS[row["st_text"].to_s.strip.downcase.tr("_", " ")]
      return if name.nil?

      event = {
        event: name,
        email: row["email"].to_s.strip.downcase,
        message_id: Email::MessageIdService.message_id_clean(row["mid"].to_s.strip).to_s,
        subject: row["sub"].presence,
        occurred_at: time(row["ts"].to_s.strip),
      }
      return event if event.values_at(:email, :message_id, :occurred_at).all?(&:present?)

      @unreadable += 1
      nil
    end

    def time(text)
      time =
        if (parts = text.match(DAY_FIRST))
          day, month, year, hour, minute, second = parts.captures.map(&:to_i)
          @zone.local(year, month, day, hour, minute, second)
        elsif text.match?(/\A\d{10}\z/)
          Time.zone.at(text.to_i)
        else
          @zone.parse(text)
        end
      time if time && time <= 1.day.from_now
    rescue ArgumentError
      nil
    end

    def fresh
      @fresh ||=
        begin
          seen = stored_times
          events.select do |event|
            times = seen[event.values_at(:message_id, :event, :email)]
            next if times.any? { |time| (time - event[:occurred_at]).abs <= SAME_EVENT }
            times << event[:occurred_at]
          end
        end
    end

    def stored_times
      times = Hash.new { |hash, key| hash[key] = [] }
      events
        .map { |event| event[:message_id] }
        .uniq
        .each_slice(1000) do |ids|
          Event
            .where(message_id: ids)
            .pluck(:message_id, :event, :email, :occurred_at)
            .each { |id, name, email, time| times[[id, name, email]] << time }
        end
      times
    end

    # Members whose emails would stop because of this import.
    def over_limit
      bounces = fresh.filter_map { |event| Recorder.new(payload(event)).pending_bounce }
      limit = SiteSetting.bounce_score_threshold

      bounces
        .uniq { |bounce| bounce[:email_log].id }
        .group_by { |bounce| bounce[:email_log].user }
        .filter_map do |user, list|
          score = user.user_stat.bounce_score
          user.username if score < limit && score + list.sum { |bounce| bounce[:score] } >= limit
        end
        .sort
    end

    def payload(event)
      {
        "event" => event[:event],
        "email" => event[:email],
        "message-id" => event[:message_id],
        "subject" => event[:subject],
        "ts_event" => event[:occurred_at].to_i,
      }
    end

    def store(events)
      emails = events.map { |event| event[:email] }.uniq
      users =
        UserEmail
          .where("LOWER(email) IN (?)", emails)
          .pluck(Arel.sql("LOWER(email)"), :user_id)
          .to_h
      now = Time.zone.now

      Event.insert_all(
        events.map do |event|
          event.merge(
            email: event[:email].first(513),
            message_id: event[:message_id].first(1000),
            subject: event[:subject]&.first(500),
            user_id: users[event[:email]],
            created_at: now,
          )
        end,
      )
    end
  end
end
