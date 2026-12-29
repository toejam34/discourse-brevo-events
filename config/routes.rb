# frozen_string_literal: true

Discourse::Application.routes.draw do
  post "/webhooks/brevo" => "discourse_brevo_events/webhooks#brevo"

  scope "/admin/plugins/discourse-brevo-events", constraints: AdminConstraint.new do
    get "/figures" => "discourse_brevo_events/figures#show"
  end
end
