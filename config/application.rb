require_relative 'boot'

require 'rails'
require 'action_controller/railtie'
require 'action_view/railtie'

Bundler.require(*Rails.groups)

module FreeregImageManagement
  # Settings for this server, from config/mongo_config.yml (the same file and keys as the old app):
  #   imagedirectory            folder holding <chapman code>/<register folder>/<image files>
  #   image_server_access       the key FreeREG signs its links with (shared with FreeREG's mongo_config.yml)
  #   allow_unsigned_access     false refuses links that carry the key itself instead of a signature (default true
  #                             until every FreeREG site signs its links)
  #   application_website       FreeREG address to return to, e.g. https://www.freereg.org.uk/
  #   application_test_website  FreeREG test address, used when the request came from a test3 address
  def self.server_config
    @server_config ||= begin
      file = File.expand_path('mongo_config.yml', __dir__)
      File.exist?(file) ? (YAML.load_file(file, aliases: true)[Rails.env] || {}) : {}
    end
  end

  class Application < Rails::Application
    config.load_defaults 8.1
    config.autoload_lib(ignore: %w[tasks])

    settings = FreeregImageManagement.server_config
    config.imagedirectory = settings['imagedirectory']
    config.image_server_access = settings['image_server_access']
    config.allow_unsigned_access = settings.fetch('allow_unsigned_access', true)
    config.application_website = settings['application_website']
    config.application_test_website = settings['application_test_website']

    # Keep the access key (old links) and signatures out of the Rails log
    config.filter_parameters += %i[image_server_access sig passw secret token _key]

    config.session_store :cookie_store, key: '_freereg_image_server_session', expire_after: 8 * 60 * 60
  end
end
