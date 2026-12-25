require_relative '../../lib/omni_auth/strategies/email'
require_relative '../../lib/omni_auth/same_origin_protection'

OmniAuth.config.logger = Rails.logger
OmniAuth.config.request_validation_phase = OmniAuth::SameOriginProtection

Rails.application.config.middleware.use OmniAuth::Builder do
  provider :google_oauth2, ENV['GOOGLE_CONSUMER_KEY'], ENV['GOOGLE_CONSUMER_SECRET'], verify_iss: false
  provider :github, {
    setup: proc do |env|
      host = env['SERVER_NAME']
      tld = host[/(.+\.)?(.+\..+)/, 2]
      token = tld.delete('-').split('.').join('_').upcase
      name = "OMNIAUTH_GITHUB_#{token}"

      env['omniauth.strategy'].options[:client_id]     = ENV["#{name}_KEY"]
      env['omniauth.strategy'].options[:client_secret] = ENV["#{name}_SECRET"]
    end,
  }
  provider :email
end
