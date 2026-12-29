# frozen_string_literal: true

module ::DiscourseBrevoEvents
  class Engine < ::Rails::Engine
    engine_name PLUGIN_NAME
    isolate_namespace DiscourseBrevoEvents
    config.autoload_paths << File.join(config.root, "lib")
  end
end
