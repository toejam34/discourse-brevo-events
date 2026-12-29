# frozen_string_literal: true

describe Admin::EmailLogsController do
  fab!(:admin)
  fab!(:user) { Fabricate(:user, email: "member@example.com") }

  let(:message_id) { "0a1b2c3d-1111-2222-3333-444455556666@test.localhost" }
  let!(:email_log) do
    Fabricate(
      :email_log,
      user: user,
      to_address: "Member@example.com",
      message_id: message_id,
      bounce_key: SecureRandom.hex,
    )
  end

  before do
    SiteSetting.brevo_events_enabled = true
    sign_in(admin)
  end

  def bounce(extra = {})
    DiscourseBrevoEvents::Recorder.record(
      {
        "event" => "soft_bounce",
        "email" => "member@example.com",
        "message-id" => "<#{message_id}>",
        "subject" => "What's new",
        "reason" => "530 5.1.0 sender rejected",
        "ts_event" => 1_798_502_400,
      }.merge(extra),
    )
  end

  def details
    get "/admin/email-logs/incoming_from_bounced/#{email_log.id}.json"
  end

  it "shows Brevo's reason for a bounce" do
    bounce
    details

    expect(response.status).to eq(200)
    expect(response.parsed_body).to include(
      "error" => "Soft bounce, reported by Brevo",
      "error_description" => "530 5.1.0 sender rejected",
      "subject" => "What's new",
      "body" => "530 5.1.0 sender rejected",
    )
  end

  it "says so when Brevo gave no reason" do
    bounce("reason" => nil)
    details

    expect(response.status).to eq(200)
    expect(response.parsed_body["body"]).to eq("Brevo gave no reason.")
  end

  it "leaves other bounces to Discourse" do
    email_log.update!(bounced: true)
    details
    expect(response.status).to eq(404)
  end

  it "leaves every bounce to Discourse when the plugin is off" do
    bounce
    SiteSetting.brevo_events_enabled = false
    details
    expect(response.status).to eq(404)
  end

  it "is for admins only" do
    bounce
    sign_in(user)
    details
    expect(response.status).to eq(404)
  end
end
