# frozen_string_literal: true

module DiscourseBrevoEvents
  class FiguresController < ::Admin::AdminController
    requires_plugin PLUGIN_NAME

    MAX_DAYS = 90

    def show
      days = params.fetch(:days, 7).to_i.clamp(1, MAX_DAYS)
      figures = Figures.new(days: days, timezone: params[:timezone])
      render json: figures.as_json.merge(webhook_url: webhook_url)
    end

    private

    def webhook_url
      SiteSetting.brevo_events_token = SecureRandom.hex(24) if SiteSetting.brevo_events_token.blank?

      "#{Discourse.base_url}/webhooks/brevo?token=#{SiteSetting.brevo_events_token}"
    end
  end
end
