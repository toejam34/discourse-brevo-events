# frozen_string_literal: true

describe DiscourseBrevoEvents::ImportsController do
  fab!(:admin)
  fab!(:moderator)
  fab!(:user) { Fabricate(:user, email: "member@example.com") }

  let(:header) { "st_text,ts,sub,frm,email,tag,mid,link" }

  before do
    SiteSetting.brevo_events_enabled = true
    freeze_time Time.utc(2026, 7, 10)
    sign_in(admin)
  end

  def line(name, time, message_id, email: "Member@example.com")
    %(#{name},#{time},"What's new, today",forum@example.com,#{email},,<#{message_id}>,)
  end

  def upload(*lines, preview: false, head: header)
    file = Tempfile.new(%w[logs .csv])
    file.write([head, *lines].join("\n"))
    file.rewind
    post "/admin/plugins/discourse-brevo-events/import.json",
         params: {
           file: Rack::Test::UploadedFile.new(file.path, "text/csv"),
           preview: preview,
           timezone: "Europe/London",
         }
  end

  def add_log(message_id)
    Fabricate(:email_log, user: user, to_address: user.email, message_id: message_id)
  end

  it "is for admins only" do
    sign_in(moderator)
    upload(line("Delivered", "01-07-2026 10:00:00", "a@x"))
    expect(response.status).to eq(404)
  end

  it "imports events with their own dates, once" do
    log = add_log("a@x")
    lines = [
      line("Soft bounce", "01-07-2026 10:00:05", "a@x"),
      line("Sent", "01-07-2026 10:00:00", "a@x"),
      line("Delivered", "2026-07-01T10:00:00Z", "b@x", email: "other@example.com"),
      line("First opening", "01-07-2026 11:00:00", "b@x"),
    ]

    2.times { upload(*lines) }

    expect(response.status).to eq(200)
    expect(response.parsed_body).to include("total" => 0, "known" => 3)
    expect(
      DiscourseBrevoEvents::Event.pluck(:event, :email, :user_id, :occurred_at),
    ).to contain_exactly(
      ["soft_bounce", "member@example.com", user.id, Time.utc(2026, 7, 1, 9, 0, 5)],
      ["request", "member@example.com", user.id, Time.utc(2026, 7, 1, 9)],
      ["delivered", "other@example.com", nil, Time.utc(2026, 7, 1, 10)],
    )
    expect(log.reload.bounced).to eq(true)
    expect(user.user_stat.reload.bounce_score).to eq(SiteSetting.soft_bounce_score)
  end

  it "skips an event the webhook already stored a few seconds apart" do
    DiscourseBrevoEvents::Event.create!(
      event: "soft_bounce",
      email: user.email,
      message_id: "a@x",
      occurred_at: Time.utc(2026, 7, 1, 9, 0, 40),
    )

    upload(line("Soft bounce", "01/07/2026 10:00", "a@x"))

    expect(response.parsed_body).to include("total" => 0, "known" => 1)
    expect(DiscourseBrevoEvents::Event.count).to eq(1)
  end

  it "shows what an import would do without doing it" do
    SiteSetting.bounce_score_threshold = 4
    %w[a@x b@x].each { |id| add_log(id) }

    upload(
      line("Hard bounce", "01-07-2026 10:00:00", "a@x"),
      line("Hard bounce", "02-07-2026 10:00:00", "b@x"),
      line("Delivered", "not a date", "c@x"),
      preview: true,
    )

    expect(response.parsed_body).to include(
      "total" => 2,
      "unreadable" => 1,
      "counts" => {
        "hard_bounce" => 2,
      },
      "over_limit" => [user.username],
    )
    expect(DiscourseBrevoEvents::Event.count).to eq(0)
    expect(user.user_stat.reload.bounce_score).to eq(0)
  end

  it "refuses a file that isn't from Brevo" do
    upload("1,2", head: "a,b")
    expect(response.status).to eq(422)
  end
end
