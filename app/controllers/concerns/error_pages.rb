# frozen_string_literal: true

module ErrorPages
  KNOWN_ERRORS = [400, 404, 422, 500].freeze

  # Only browsers get to see a page, everybody else just the status
  private def render_error(status)
    return head(status) unless request.format&.html?

    # The error may have happened before the language was set
    switch_locale
    fallback = status < 500 ? 400 : 500
    @error = KNOWN_ERRORS.include?(status) ? status : fallback
    render 'errors/show', layout: 'error', formats: [:html], status:
  end
end
