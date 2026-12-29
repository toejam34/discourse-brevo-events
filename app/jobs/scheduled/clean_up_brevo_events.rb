# frozen_string_literal: true

module Jobs
  class CleanUpBrevoEvents < ::Jobs::Scheduled
    every 1.day

    def execute(_args)
      DiscourseBrevoEvents::Event.where(
        occurred_at: ...SiteSetting.brevo_events_keep_days.days.ago,
      ).delete_all
    end
  end
end
