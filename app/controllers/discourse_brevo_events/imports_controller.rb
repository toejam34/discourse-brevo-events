# frozen_string_literal: true

module DiscourseBrevoEvents
  class ImportsController < ::Admin::AdminController
    requires_plugin PLUGIN_NAME

    MAX_SIZE = 10.megabytes

    def create
      file = params.require(:file)
      raise Discourse::InvalidParameters.new(:file) if !file.respond_to?(:read)
      return render_json_error(I18n.t("brevo_events.import.too_big")) if file.size > MAX_SIZE

      importer = Importer.new(file.read, timezone: params[:timezone])
      render json: params[:preview] == "true" ? importer.preview : importer.import
    rescue Importer::InvalidFile
      render_json_error(I18n.t("brevo_events.import.invalid"))
    end
  end
end
