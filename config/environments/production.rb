Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false
  config.action_controller.perform_caching = true

  # Apache serves public/ (stylesheets, javascripts, thumbnails in public/images)
  config.public_file_server.enabled = false

  config.log_level = :info
  config.log_tags = [:request_id]
  config.i18n.fallbacks = true
  config.active_support.report_deprecations = false

  # The old app kept secret_key_base in config/secrets.yml; read it from there, or from SECRET_KEY_BASE
  secrets_file = Rails.root.join('config', 'secrets.yml')
  if ENV['SECRET_KEY_BASE'].blank? && secrets_file.exist?
    config.secret_key_base = YAML.load_file(secrets_file, aliases: true).dig('production', 'secret_key_base')
  end
end
