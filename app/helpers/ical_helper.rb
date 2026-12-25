# frozen_string_literal: true

module IcalHelper
  # The name is what calendar apps show for a subscription, a single event doesn't need one
  def icalendar(*events, name: nil)
    cal = Icalendar::Calendar.new
    %w[NAME X-WR-CALNAME].each { |property| cal.append_custom_property(property, name) } if name
    events.map do |event|
      cal.event do |item|
        # Always the same, so that calendar apps update an event instead of adding it again
        item.uid         = "event-#{event.id}@onruby.eu"
        item.summary     = event.name
        item.description = "#{event.description} #{event_url(event)}"
        item.dtstart     = Icalendar::Values::DateTime.new event.date.utc, tzid: 'UTC'
        item.dtend       = Icalendar::Values::DateTime.new event.end_date.utc, tzid: 'UTC'
        item.url         = event_url(event)
        item.location    = [event.location.name, event.location.address].compact.join(',') if event.location
        item.append_custom_property('STRUCTURED-DATA', json_ld_reference(event))
      end
    end
    cal.to_ical
  end

  # RFC 9073, section 6.6: points each VEVENT at its schema.org JSON-LD representation.
  def json_ld_reference(event)
    Icalendar::Values::Uri.new(event_url(event, format: :jsonld), 'fmttype' => 'application/ld+json', 'schema' => 'https://schema.org/Event')
  end

  def calendar_link
    link_to t('event.subscribe'), calendar_user_url(id: current_user, format: :ics, only_path: false, protocol: 'webcal')
  end
end
