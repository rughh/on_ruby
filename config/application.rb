require_relative "boot"

# remove active-storage so the fucker won't try to load the config
%w[
  active_record/railtie
  action_controller/railtie
  action_view/railtie
  action_mailer/railtie
  active_job/railtie
  rails/test_unit/railtie
  sprockets/railtie
].each do |railtie|
  require railtie
end

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module OnRuby
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.0

    # Settings in config/environments/* take precedence over those specified here.
    # Application configuration should go into files in config/initializers
    # -- all .rb files in that directory are automatically loaded.

    # Error pages in the language of the visitor. public/500.html is the last resort.
    config.exceptions_app = ->(env) { ErrorsController.call(env) }

    # The language in the address is optional, event_path(event) must not take the event for it
    config.action_controller.default_url_options = { path_params: { locale: nil } }
    config.action_mailer.default_url_options = { path_params: { locale: nil } }

    # Set Time.zone default to the specified zone and make Active Record auto-convert to this zone.
    # Run "rake -D time" for a list of tasks for finding time zone names. Default is UTC.
    config.time_zone = 'Europe/Berlin'

    # The default locale is :en and all translations from config/locales/*.rb,yml are auto loaded.
    config.i18n.locale = config.i18n.default_locale = :de
    config.i18n.fallbacks = [I18n.default_locale]
    config.i18n.available_locales = %i[de en es pl]
    config.i18n.enforce_available_locales = true
    # Transliteration only, so slugs expand umlauts: "ü" -> "ue", not "u".
    config.rails_i18n.enabled_modules = [:transliteration]

    # Configure the default encoding used in templates for Ruby 1.9.
    config.encoding = 'utf-8'

    # Configure sensitive parameters which will be filtered from the log file.
    config.log_tags = [:host]

    # Configure generators.
    config.generators do |g|
      g.template_engine :slim
      g.test_framework :rspec, fixture: true, views: false
      g.integration_tool :rspec, fixture: true, views: true
      g.fixture_replacement :factory_bot, dir: 'spec/support/factories'
      g.stylesheet_engine = :sass
    end

    config.sass.quiet_deps = true
    config.sass.silence_deprecations = ['import']
  end
end
