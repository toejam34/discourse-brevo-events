# frozen_string_literal: true

describe DiscourseBrevoEvents::FiguresController do
  fab!(:admin)
  fab!(:moderator)
  fab!(:user)

  let(:url) { "/admin/plugins/discourse-brevo-events/figures.json" }

  before { SiteSetting.brevo_events_enabled = true }

  def add_event(name, at, message_id: SecureRandom.uuid)
    DiscourseBrevoEvents::Event.create!(
      event: name,
      email: user.email,
      user: user,
      message_id: message_id,
      occurred_at: at,
    )
  end

  it "is for admins only" do
    get url
    expect(response.status).to eq(404)

    sign_in(moderator)
    get url
    expect(response.status).to eq(404)
  end

  it "counts emails per day in the given time zone" do
    freeze_time Time.utc(2026, 7, 2, 12)
    Fabricate(:email_log, user: user, created_at: Time.utc(2026, 7, 1, 23, 30))
    Fabricate(:email_log, user: user, created_at: Time.utc(2026, 7, 1, 12))
    add_event("delivered", Time.utc(2026, 7, 1, 23, 30))
    add_event("soft_bounce", Time.utc(2026, 7, 1, 12), message_id: "same")
    add_event("soft_bounce", Time.utc(2026, 7, 1, 13), message_id: "same")

    sign_in(admin)
    get url, params: { days: 2, timezone: "Europe/London" }

    expect(response.status).to eq(200)
    today, yesterday = response.parsed_body["days"]
    expect(today).to include("date" => "2026-07-02", "forum_sent" => 1, "delivered" => 1)
    expect(yesterday).to include("date" => "2026-07-01", "forum_sent" => 1, "soft_bounce" => 1)
    expect(response.parsed_body["problems"].map { |p| p["username"] }).to eq([user.username] * 2)
  end

  it "makes a webhook address once and keeps it" do
    sign_in(admin)
    get url
    first = response.parsed_body["webhook_url"]
    get url

    expect(first).to match(%r{/webhooks/brevo\?token=\h{48}\z})
    expect(response.parsed_body["webhook_url"]).to eq(first)
  end
end
