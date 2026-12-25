# frozen_string_literal: true

module LocaleDetection
  protected

  def switch_locale
    preferred = (available_accepted_locales || default_locale).to_s
    chosen = [params[:locale], cookies[:locale]].find { |locale| allowed_locale?(locale) } || preferred

    I18n.locale = chosen
    remember_locale(chosen == preferred ? nil : chosen)
  end

  # The browser already tells us its language, so only a different choice needs a cookie
  def remember_locale(locale)
    return if locale == cookies[:locale]
    return cookies.delete(:locale, domain: request.domain) unless locale

    cookies[:locale] = { value: locale, expires: 1.year.from_now, domain: request.domain }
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

  def accepted_locales
    locales = parsed_accepted_locales.sort_by(&:last).reverse
    locales.map(&:first)
  end

  def parsed_accepted_locales
    accepted_locales = request.env['HTTP_ACCEPT_LANGUAGE']&.split(',')
    return [] unless accepted_locales

    accepted_locales.map do |prefered_locale|
      locale, quality = prefered_locale.strip.split(/;(?:q=)/)
      [locale.strip.to_sym, quality&.to_f || 1.0]
    end
  end
end
