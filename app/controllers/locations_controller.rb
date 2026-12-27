# frozen_string_literal: true

class LocationsController < ApplicationController
  include Design2026

  # A map is the same for everyone, and it could not be cached with the cookie for the language
  skip_before_action :setup, if: :map?

  # Not "location", redirect_to needs the method of that name
  expose(:venue, model: :location, find: ->(id, scope) { scope.from_slug(id) })
  expose(:locations)  { Location.hosting.ordered }
  expose(:organizers) { User.organizers.with_counts }
  expose(:stats)      { Event.stats }

  def index
    respond_to do |format|
      format.html
      format.svg { render_map StaticMap.for_locations(locations) }
    end
  end

  def show
    respond_to do |format|
      format.html
      format.svg { render_map StaticMap.for_location(venue) }
    end
  end

  # Only the map, for the home page
  def recent = render_map(StaticMap.for_locations(Location.recent))

  def none; end

  private def map?
    request.format.svg?
  end

  private def render_map(map)
    return head(:not_found) unless map

    svg = cache(map.key, expires_in: StaticMap::EXPIRES_IN, skip_nil: true) { map.to_svg }
    return head(:service_unavailable) unless svg

    expires_in 1.week, public: true
    send_data svg, type: :svg, disposition: :inline
  end
end
