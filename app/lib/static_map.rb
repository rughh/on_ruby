# frozen_string_literal: true

# A map that we draw from OpenStreetMap data and serve ourselves, so that visitors never contact a
# map service. Only we decide which maps exist: one for every location, one for all locations
# of a community and one for the recent ones. The tiles are cached here, the finished map is cached by the controller.
class StaticMap
  TILE_URL = 'https://vector.openstreetmap.org/shortbread_v1/%<zoom>d/%<x>d/%<y>d.mvt'
  TILE_SIZE = 512
  MAX_TILE_ZOOM = 14

  LOCATION = { zoom: 15, width: 640, height: 440, min_width: 640 }.freeze
  CITY = { zoom: 12.5, width: 1120, height: 600, min_width: 860 }.freeze
  # The part of the city map that is visible on every screen, so all pins have to be in there
  VISIBLE = { width: 400, height: 340 }.freeze

  # OpenStreetMap asks for at least 7 days, but the streets don't change that often
  EXPIRES_IN = 90.days
  RETRY_AFTER = 5.minutes
  # Has to be changed when the drawing changes
  VERSION = 1

  FAILED = 'failed'
  DRAWING = Mutex.new
  # A page has up to two maps
  QUEUE = Concurrent::Semaphore.new(3)
  private_constant :FAILED, :DRAWING, :QUEUE

  class << self
    attr_writer :cache

    # Not the Rails cache: that one is small and in memory, so it would forget the tiles all the time
    def cache
      @cache ||= ActiveSupport::Cache::FileStore.new(Rails.root.join('tmp/cache/tiles'))
    end

    def for_location(location)
      new(lat: location.lat, long: location.long, **LOCATION) if location.geocoded? && !location.virtual?
    end

    # Shows all locations around the center of the community. Others are ignored, because a single
    # wrong address would zoom out to the whole world.
    def for_locations(locations, center: Whitelabel[:location])
      points = locations.reject(&:virtual?).select(&:geocoded?).map { |location| [location.lat, location.long] }
      return if points.empty?

      range = 40 * (2**(12 - center[:zoom]))
      near = points.select { |point| Geocoder::Calculations.distance_between(point, [center[:lat], center[:long]], units: :km) < range }
      fit(near.presence || points)
    end

    # Position in the world from 0 to 1 (Web Mercator)
    def project(lat, long)
      [(long + 180) / 360.0, (1 - (Math.asinh(Math.tan(lat * Math::PI / 180)) / Math::PI)) / 2]
    end

    private def fit(points)
      (left, right), (top, bottom) = points.map { |point| project(*point) }.transpose.map(&:minmax)
      zoom = [[VISIBLE[:width], right - left], [VISIBLE[:height], bottom - top]].map do |pixels, size|
        size.zero? ? CITY[:zoom] : Math.log2(pixels / size / TILE_SIZE)
      end.min
      zoom = zoom.clamp(3, CITY[:zoom]).floor(1)
      lats, longs = points.transpose.map(&:minmax)

      new(lat: lats.sum / 2, long: longs.sum / 2, **CITY, zoom:)
    end
  end

  attr_reader :zoom, :width, :height, :min_width

  delegate :cache, to: :class

  # Below min_width, the page cuts the map off instead of making it smaller
  def initialize(lat:, long:, zoom:, width:, height:, min_width: width) # rubocop:disable Metrics/ParameterLists
    @lat = lat.round(4)
    @long = long.round(4)
    @zoom = zoom
    @width = width
    @height = height
    @min_width = min_width
  end

  def key
    [VERSION, @lat, @long, zoom, width, height].join('/')
  end

  # A different address for a different map, so that browsers can keep it
  def digest
    Digest::SHA256.hexdigest(key).first(8)
  end

  # Returns nil if the map isn't available at the moment. Draws one map at a time, only lets a few
  # requests wait for that and stops for a while after a failure. So many requests at once can
  # neither cause many downloads nor keep the server busy.
  def to_svg
    return unless QUEUE.try_acquire

    begin
      DRAWING.synchronize { draw unless cache.exist?(FAILED) }
    ensure
      QUEUE.release
    end
  end

  # Position of a coordinate in pixels
  def position(lat, long)
    x, y = self.class.project(lat, long)
    left, top = origin

    [(x * scale) - left, (y * scale) - top]
  end

  # Yields the tiles together with their position and size in pixels
  def each_tile
    tile_zoom = zoom.floor.clamp(0, MAX_TILE_ZOOM)
    count = 2**tile_zoom
    size = scale / count.to_f
    left, top = origin

    (left.fdiv(size).floor..((left + width) / size).floor).each do |x|
      (top.fdiv(size).floor..((top + height) / size).floor).each do |y|
        next unless x.between?(0, count - 1) && y.between?(0, count - 1)

        yield VectorTile.new(tile(tile_zoom, x, y)), (x * size) - left, (y * size) - top, size
      end
    end
  end

  private def draw
    Drawing.new(self).to_svg
  rescue Faraday::Error, ArgumentError => e
    Rails.logger.warn("map #{key} is not available: #{e.message}")
    cache.write(FAILED, true, expires_in: RETRY_AFTER)
    nil
  end

  private def scale
    TILE_SIZE * (2**zoom)
  end

  private def origin
    x, y = self.class.project(@lat, @long)

    [(x * scale) - (width / 2.0), (y * scale) - (height / 2.0)]
  end

  # Reads a tile before it is cached, so that an error page is never kept
  private def tile(zoom, column, row)
    cache.fetch("#{zoom}/#{column}/#{row}", expires_in: EXPIRES_IN) do
      download(zoom, column, row).tap { |data| VectorTile.new(data) }
    end
  end

  # https://operations.osmfoundation.org/policies/vector/ asks for a User-Agent that names a contact
  private def download(zoom, column, row)
    @http ||= Faraday.new(headers: Geocoder.config.http_headers, request: { open_timeout: 2, timeout: 5 }) do |http|
      http.response :raise_error
    end
    @http.get(format(TILE_URL, zoom:, x: column, y: row)).body
  end
end
