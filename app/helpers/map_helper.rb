# frozen_string_literal: true

module MapHelper
  def single_map(location)
    map = StaticMap.for_location(location) if location
    return unless map

    pin = tag.span(class: 'static-map__pin', style: 'left: 50%; top: 50%')
    static_map(map, location_path(location, **picture(map)), pin)
  end

  # The locations have to be the same ones that the controller draws the picture for
  def map(locations, url: :locations_path)
    map = StaticMap.for_locations(locations)
    return unless map

    pins = locations.reject(&:virtual?).select(&:geocoded?).filter_map { |location| map_pin(map, location) }
    static_map(map, public_send(url, **picture(map)), safe_join(pins))
  end

  private def static_map(map, url, pins)
    # The page already says where it is, the picture adds nothing for people who can't see it
    image = image_tag(url, alt: '', width: map.width, height: map.height, loading: :lazy)
    image = tag.picture(tag.source(srcset: "#{url}#dark", media: '(prefers-color-scheme: dark)') + image) if Whitelabel.label&.design_2026?
    credit = link_to('© OpenStreetMap', 'https://www.openstreetmap.org/copyright', class: 'static-map__credit')

    size = "--min-width: #{map.min_width}px; --ratio: #{map.width.fdiv(map.height).round(3)}"

    tag.div(tag.div(image + pins, class: 'static-map__picture', style: size) + credit, class: 'static-map')
  end

  # The same picture for every language, so that it is only cached once
  private def picture(map) = { format: :svg, v: map.digest, path_params: { locale: nil } }

  private def map_pin(map, location)
    left, top = map.position(location.lat, location.long)
    return unless left.between?(0, map.width) && top.between?(0, map.height)

    style = format('left: %.2f%%; top: %.2f%%', 100 * left / map.width, 100 * top / map.height)
    link_to('', location, class: 'static-map__pin', style:, title: location.name, 'aria-label': location.name)
  end
end
