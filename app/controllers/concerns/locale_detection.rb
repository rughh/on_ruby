# frozen_string_literal: true

# The address decides about the language: /en/events is always English, /events follows the browser
module LocaleDetection
  extend ActiveSupport::Concern

  included do
    before_action :redirect_language_query
  end

  protected

  # Links stay in the language of the address, or without one
  def default_url_options
    super.merge(path_params: { locale: request.path_parameters[:locale] })
  end

  def switch_locale
    # Kept from the time when the language was stored in a cookie, can go in 2028
    cookies.delete(:locale, domain: request.domain) if cookies[:locale]

    locale = locale_from_path
    # Tells caches that the page looks different in other browsers
    response.headers['Vary'] = 'Accept-Language' unless locale
    I18n.locale = locale || available_accepted_locales || default_locale
  end

  # From the original path, because pages for errors and unknown addresses have no route with a language
  def locale_from_path
    locale = request.original_fullpath[%r{\A/(\w+)(?=[/?]|\z)}, 1]
    locale if allowed_locale?(locale)
  end

  # The addresses used to be /events?locale=en
  def redirect_language_query
    locale = request.query_parameters[:locale]
    return unless request.get? && allowed_locale?(locale) && !locale_from_path
    return unless request.route_uri_pattern.to_s.include?(':locale')

    query = request.query_parameters.except(:locale).to_query.presence
    redirect_to ["/#{locale}#{request.path.chomp('/')}", query].compact.join('?'), status: :moved_permanently
  end

  def allowed_locale?(locale)
    I18n.available_locales.include?(:"#{locale}")
  end

  def default_locale
    Whitelabel.label ? Whitelabel[:default_locale] : I18n.default_locale
  end

  def available_accepted_locales
    (accepted_locales & I18n.available_locales).first
  end

  # "de-DE,en;q=0.8" => [:de, :en], the first one wins if they are ranked the same
  def accepted_locales
    entries = request.headers['Accept-Language'].to_s.split(',').map(&:strip).compact_blank
    ranked = entries.each_with_index.sort_by { |entry, index| [-(entry[/;\s*q=([\d.]+)/, 1] || 1).to_f, index] }

    # Some browsers only send "de-DE", without "de"
    ranked.map { |entry, _| entry[/\A\w*/].downcase.to_sym }
  end
end
