Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = ENV['CI'].present?
  config.consider_all_requests_local = true
  config.action_controller.perform_caching = false
  config.public_file_server.enabled = true
  config.action_dispatch.show_exceptions = :rescuable
  config.action_controller.allow_forgery_protection = false
  config.active_support.deprecation = :stderr

  config.imagedirectory = Rails.root.join('tmp', 'test_images').to_s
  config.image_server_access = 'test-access-key'
  config.allow_unsigned_access = true
  config.application_website = 'https://www.freereg.org.uk/'
  config.application_test_website = 'https://test3.freereg.org.uk/'
end
