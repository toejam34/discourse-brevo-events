# frozen_string_literal: true

describe Jobs::CleanUpBrevoEvents do
  it "removes only events older than the setting" do
    SiteSetting.brevo_events_keep_days = 30
    [31, 29].each do |age|
      DiscourseBrevoEvents::Event.create!(
        event: "delivered",
        email: "a@example.com",
        message_id: age.to_s,
        occurred_at: age.days.ago,
      )
    end

    described_class.new.execute({})

    expect(DiscourseBrevoEvents::Event.pluck(:message_id)).to eq(["29"])
  end
end
