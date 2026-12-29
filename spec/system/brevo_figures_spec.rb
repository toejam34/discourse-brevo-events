# frozen_string_literal: true

describe "Brevo figures" do
  fab!(:admin)
  fab!(:user)

  before do
    SiteSetting.brevo_events_enabled = true
    DiscourseBrevoEvents::Event.create!(
      event: "hard_bounce",
      email: user.email,
      user: user,
      message_id: "one",
      reason: "550 5.1.1 No such user",
      occurred_at: 10.days.ago,
    )
    sign_in(admin)
  end

  it "shows the figures and problems for the chosen period" do
    visit("/admin/plugins/discourse-brevo-events/figures")

    expect(page).to have_css(".brevo-figures__days tbody tr", count: 7)
    expect(page).to have_no_css(".brevo-figures__problems")

    find(".brevo-figures__ranges .btn", text: "30 days").click

    expect(page).to have_css(".brevo-figures__days tbody tr", count: 30)
    expect(page).to have_css(".brevo-figures__problems", text: user.username)
    expect(page).to have_css(".brevo-figures__problems", text: "550 5.1.1 No such user")
  end

  it "imports a log file from Brevo after showing what's in it" do
    visit("/admin/plugins/discourse-brevo-events/figures")
    attach_file("brevo-import-file", File.expand_path("../fixtures/brevo-logs.csv", __dir__))

    expect(page).to have_css(".brevo-figures__found", text: "2 new events")
    expect(DiscourseBrevoEvents::Event.count).to eq(1)

    find(".brevo-figures__confirm").click

    expect(page).to have_css(".brevo-figures__imported", text: "2 events imported.")
    expect(DiscourseBrevoEvents::Event.count).to eq(3)
  end
end
