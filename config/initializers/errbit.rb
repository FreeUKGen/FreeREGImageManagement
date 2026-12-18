# Errors go to Errbit when config/errbit.yml (kept on the server, not in git) has an api_key and host.
errbit_file = Rails.root.join('config', 'errbit.yml')
errbit = errbit_file.exist? ? (YAML.load_file(errbit_file, aliases: true)[Rails.env] || {}) : {}

if errbit['api_key'].present? && errbit['host'].present?
  host = errbit['host'].to_s
  unless host.start_with?('http')
    scheme = errbit['secure'].to_s == 'true' || errbit['port'].to_s == '443' ? 'https' : 'http'
    host = "#{scheme}://#{host}#{":#{errbit['port']}" if errbit['port'].present? && !%w[80 443].include?(errbit['port'].to_s)}"
  end

  Airbrake.configure do |config|
    config.project_id = 1
    config.project_key = errbit['api_key']
    config.host = host
    config.environment = Rails.env
    config.ignore_environments = %w[development test]
    config.remote_config = false
    config.performance_stats = false
    config.query_stats = false
    config.job_stats = false
  end
end
