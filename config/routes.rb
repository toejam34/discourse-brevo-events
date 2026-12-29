# frozen_string_literal: true

Discourse::Application.routes.draw do
  post "/webhooks/brevo" => "discourse_brevo_events/reports#brevo"

  scope "/admin/plugins/discourse-brevo-events", constraints: AdminConstraint.new do
    get "/figures" => "discourse_brevo_events/figures#show"
    post "/import" => "discourse_brevo_events/imports#create"
  end
end
