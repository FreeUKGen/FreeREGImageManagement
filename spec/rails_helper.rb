ENV['RAILS_ENV'] ||= 'test'
require_relative '../config/environment'
abort('The Rails environment is running in production mode!') if Rails.env.production?
require 'rspec/rails'

RSpec.configure do |config|
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!

  # A fresh image directory for every example: KEN/reg1/page1.jpg and notes.txt
  config.before do
    root = ImageStore.root
    FileUtils.rm_rf(root)
    FileUtils.mkdir_p(root.join('KEN', 'reg1'))
    File.write(root.join('KEN', 'reg1', 'page1.jpg'), 'not really a jpg')
    File.write(root.join('KEN', 'reg1', 'notes.txt'), 'notes')
    File.write(root.join('secret.txt'), 'outside any register folder')
  end
end
