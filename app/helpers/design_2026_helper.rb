# frozen_string_literal: true

module Design2026Helper
  ROUTE_SERVICES = {
    'Google Maps' => 'https://www.google.com/maps/dir/?api=1&destination=',
    'Apple Maps' => 'https://maps.apple.com/?daddr=',
    'OpenStreetMap' => 'https://www.openstreetmap.org/directions?to=',
  }.freeze

  def landing_page_url
    host = Rails.env.development? ? 'http://www.onruby.localhost:3000' : 'https://www.onruby.eu'

    "#{host}/#{params[:locale]}"
  end

  # Regular dates only, communities with a custom rhythm don't have a date that can be calculated
  def next_regular_dates(labels, limit: 4)
    labels.reject(&:custom_recurring)
          .filter_map { |label| [label, label.next_event_date] if label.next_event_date }
          .sort_by(&:last).first(limit)
  end

  def community_event_url(label, event)
    URI.join(label_url(label), event_path(event)).to_s
  end

  def community_place(label)
    country = t("design_2026.countries.#{label.country_code}", default: label.country)

    "#{t("label.#{label.label_id}.city")}, #{country}"
  end

  def community_rhythm(label)
    in_community(label) { label.localized_recurring&.upcase_first }
  end

  # Organisations and projects that help all communities, friends are different for each of them
  def community_support
    {
      'Ruby Berlin e.V.' => 'http://rubyberlin.org/',
      'BOOT - Best Of Open Technologies e.V.' => 'https://www.bootev.org/',
      'RubyEvents.org' => 'https://www.rubyevents.org/',
    }
  end

  def other_communities
    Whitelabel.labels.select(&:enabled?) - [Whitelabel.label]
  end

  # Events, topics and some translations depend on the current label. Whitelabel.with_label
  # doesn't reset it on the main domain, where there is none.
  def in_community(label)
    current = Whitelabel.label
    Whitelabel.label = label
    yield
  ensure
    Whitelabel.label = current
  end

  def provider_name(provider)
    { 'github' => 'GitHub', 'google_oauth2' => 'Google' }.fetch(provider) { t('design_2026.email') }
  end

  def sign_in_label(provider)
    t('design_2026.sign_in_with', provider: provider_name(provider))
  end

  def route_links(location)
    ROUTE_SERVICES.transform_values { |url| "#{url}#{ERB::Util.url_encode(location.address)}" }
  end

  # Opens the form for a new event in Google Calendar, which can't open the ics file of a single event
  def google_calendar_url(event)
    location = [event.location.name, (event.location.address unless event.location.virtual?)].compact.join(', ') if event.location
    params = {
      action: 'TEMPLATE',
      text: event.name,
      dates: [event.date, event.end_date].map { |date| date.utc.strftime('%Y%m%dT%H%M%SZ') }.join('/'),
      details: event_url(event),
      location:,
    }

    "https://calendar.google.com/calendar/render?#{params.compact.to_query}"
  end

  # The date of the next regular meetup, or the rhythm if the date can't be derived from it.
  def next_regular_meetup
    date = Whitelabel[:next_event_date] unless Whitelabel[:custom_recurring]
    return l(date, format: :short) if date

    Whitelabel[:localized_recurring]&.upcase_first
  end

  # The year only matters for events that aren't coming up
  def event_date_format(event)
    event.end_date.future? ? :short : :long
  end

  # The description is required, so people enter a "-" when there is nothing to say
  def described?(record)
    record.description.to_s.match?(/[[:alnum:]]/)
  end

  # String#truncate on purpose: the result is plain text and has to be escaped in the view.
  def summary(text, length: 160)
    markdown_to_text(text)&.squish&.truncate(length, separator: ' ')
  end

  # "Ada wants to give this talk", with the name linked to the profile
  def proposal_description(topic)
    before, after = t("topic.proposal_type_descriptions.#{topic.proposal_type}", user: '|').split('|', 2)

    safe_join([before, link_to(user_name(topic.user), topic.user), after])
  end

  def meetup_locations(events, limit: 4)
    events.filter_map(&:location).reject(&:virtual?).uniq.first(limit)
  end

  def other_locations?(shown)
    Location.hosting.where.not(id: shown).exists?
  end

  def seats(event)
    count = event.participants.size
    return if count.zero?
    return t('design_2026.seats', count:, limit: event.limit) if event.limit.to_i.positive?

    t('design_2026.people', count:)
  end

  def avatar(user)
    image_tag(cache_image_path(user), alt: '', class: 'avatar', loading: 'lazy', width: 64, height: 64)
  end

  # Sponsors decide how their logo looks. A file like "appsignal-dark.svg" next to "appsignal.png" is
  # used in the dark design. Without one, the logo gets a light background there.
  def sponsor_logo(label_id, sponsor, **)
    file = "labels/#{label_id}/sponsors/#{sponsor[:banner]}"
    dark = %w[svg png].map { |type| file.sub(/\.\w+\z/, "-dark.#{type}") }.find { |path| asset_file_exists?(path) }
    logo = image_tag(file, alt: sponsor[:name], class: ('on-light' unless dark), **)
    return logo unless dark

    tag.picture(tag.source(srcset: image_path(dark), media: '(prefers-color-scheme: dark)') + logo)
  end

  def contact_links
    {
      'Discord' => Whitelabel[:discord],
      'Bluesky' => bluesky_url,
      t('design_2026.email') => "mailto:#{Whitelabel[:email]}",
      t('design_2026.mailing_list') => mailing_list_url,
      'GitHub' => (github_url if Whitelabel[:github_org].present? && Whitelabel[:github_repo].present?),
    }.compact_blank
  end

  private def bluesky_url
    "https://bsky.app/profile/#{Whitelabel[:bluesky]}.bsky.social" if Whitelabel[:bluesky].present?
  end
end
