# frozen_string_literal: true

describe DiscourseBrevoEvents::WebhooksController do
  fab!(:user) { Fabricate(:user, email: "member@example.com") }

  let(:message_id) { "0a1b2c3d-1111-2222-3333-444455556666@test.localhost" }
  let!(:email_log) do
    Fabricate(:email_log, user: user, to_address: user.email, message_id: message_id)
  end

  before do
    SiteSetting.brevo_events_enabled = true
    SiteSetting.brevo_events_token = "secret-token"
  end

  def event(name, extra = {})
    {
      "event" => name,
      "email" => "Member@example.com",
      "message-id" => "<#{message_id}>",
      "subject" => "What's new",
      "ts_event" => 1_798_502_400,
    }.merge(extra)
  end

  def report(body, token: "secret-token")
    post "/webhooks/brevo?token=#{token}", params: body, as: :json
  end

  it "refuses a wrong or missing token" do
    report(event("hard_bounce"), token: "wrong")
    expect(response.status).to eq(406)

    SiteSetting.brevo_events_token = ""
    report(event("hard_bounce"), token: "")
    expect(response.status).to eq(406)

    expect(DiscourseBrevoEvents::Event.count).to eq(0)
  end

  it "accepts the token as a header" do
    post "/webhooks/brevo",
         params: event("delivered"),
         as: :json,
         headers: {
           "Authorization" => "Bearer secret-token",
         }

    expect(response.status).to eq(200)
    expect(DiscourseBrevoEvents::Event.last).to have_attributes(
      event: "delivered",
      user_id: user.id,
    )
  end

  it "doesn't exist when the plugin is off" do
    SiteSetting.brevo_events_enabled = false
    report(event("hard_bounce"))
    expect(response.status).to eq(404)
  end

  it "marks the email as bounced and raises the member's bounce score" do
    report(event("hard_bounce", "reason" => "550 5.1.1 No such user"))

    expect(response.status).to eq(200)
    expect(email_log.reload).to have_attributes(bounced: true, bounce_error_code: "5.1.1")
    expect(user.user_stat.reload.bounce_score).to eq(SiteSetting.hard_bounce_score)
  end

  it "counts one email once, however often Brevo reports it" do
    report(event("soft_bounce"))
    report(event("soft_bounce"))
    report(event("soft_bounce", "ts_event" => 1_798_506_000))

    expect(DiscourseBrevoEvents::Event.count).to eq(2)
    expect(user.user_stat.reload.bounce_score).to eq(SiteSetting.soft_bounce_score)
  end

  it "turns off digests, and nothing else, after an unsubscribe" do
    user.user_option.update!(email_digests: true)
    level = user.user_option.email_level

    report(event("unsubscribed"))

    expect(user.user_option.reload).to have_attributes(email_digests: false, email_level: level)
    expect(email_log.reload.bounced).to eq(false)
    expect(UserHistory.last).to have_attributes(
      custom_type: "brevo_digests_off",
      subject: user.username,
    )
  end

  it "leaves digests on after an unsubscribe when the setting is off" do
    SiteSetting.brevo_events_unsubscribe_turns_off_digests = false
    user.user_option.update!(email_digests: true)

    report(event("unsubscribed"))

    expect(user.user_option.reload.email_digests).to eq(true)
  end

  it "accepts several events at once and ignores opens" do
    report([event("request"), event("delivered"), event("opened")])

    expect(response.status).to eq(200)
    expect(DiscourseBrevoEvents::Event.pluck(:event)).to contain_exactly("request", "delivered")
  end

  it "stores events for addresses and emails the forum doesn't know" do
    report(event("hard_bounce", "email" => "other@example.com", "message-id" => "<x@example.com>"))

    expect(response.status).to eq(200)
    expect(DiscourseBrevoEvents::Event.last).to have_attributes(
      email: "other@example.com",
      user_id: nil,
    )
  end
end
