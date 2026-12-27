# frozen_string_literal: true

# Draws the tiles of a map as SVG. The layers are described at https://shortbread-tiles.org/schema/1.0/
# rubocop:disable Metrics
class StaticMap
  class Drawing
    COLORS = { ground: '#f0eeeb', green: '#e0e6d8', water: '#cfdbe0', building: '#e4e0db', rail: '#d3cfcb', street: '#fff', edge: '#d8d4d0', text: '#555', title: '#231f20' }.freeze
    # Replace the colors above when the address of the picture ends with "#dark"
    DARK = { ground: '#24201f', green: '#2d3f2d', water: '#1f4a61', building: '#3b3532', rail: '#574f4b', street: '#7a716b', edge: '#24201f', text: '#f0edea', title: '#fff' }.freeze
    GREENS = %w[allotments cemetery forest garden golf_course grass grassland heath meadow park playground recreation_ground scrub village_green].to_set.freeze
    # From the bottom to the top, with their width
    STREETS = {
      'service' => 0.8, 'pedestrian' => 1.4, 'living_street' => 1.6, 'unclassified' => 1.6, 'residential' => 1.6,
      'tertiary' => 2.8, 'secondary' => 3.6, 'primary' => 4.4, 'trunk' => 5, 'motorway' => 5,
    }.freeze
    MINOR = %w[service pedestrian].freeze
    # From the most to the least important
    PLACES = %w[capital state_capital city town suburb quarter neighbourhood].freeze
    CITIES = PLACES.first(3).freeze
    LETTER = 0.56 # average width in relation to the font size

    def initialize(map)
      @map = map
      @detailed = map.zoom >= 14
      @paths = Hash.new { |hash, key| hash[key] = +'' }
      @places = []
      @street_names = []
      @used = [[(map.width / 2) - 16, (map.height / 2) - 16, (map.width / 2) + 16, (map.height / 2) + 16]]
    end

    def to_svg
      @map.each_tile do |tile, left, top, size|
        @left = left
        @top = top
        @size = size
        read(tile)
      end

      <<~SVG.delete("\n")
        <svg id="dark" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 #{@map.width} #{@map.height}" width="#{@map.width}" height="#{@map.height}">
        <style>#{font}text{font-family:Raleway,sans-serif;paint-order:stroke;stroke:#{COLORS[:ground]};stroke-width:3px;stroke-linejoin:round;text-anchor:middle}#{dark}</style>
        <rect width="100%" height="100%" fill="#{COLORS[:ground]}"/>
        #{areas}#{streets}#{place_names}#{street_names}
        </svg>
      SVG
    end

    private def read(tile)
      %w[ocean water_polygons].each { |layer| tile.each(layer) { |feature| add(:water, feature) } }
      tile.each('water_lines') { |feature| add(:river, feature) }
      tile.each('land') { |feature| add(:green, feature) if GREENS.include?(feature.properties['kind']) }
      tile.each('buildings') { |feature| add(:building, feature) } if @detailed
      tile.each('streets') { |feature| read_street(feature) }
      tile.each('place_labels') { |feature| read_place(feature) }
      tile.each('street_labels') { |feature| read_street_name(feature) } if @detailed
    end

    private def read_street(feature)
      kind = feature.properties['kind']
      return if feature.properties['tunnel'] || (!@detailed && MINOR.include?(kind))

      if feature.properties['rail']
        add(:rail, feature) if kind == 'rail'
      elsif STREETS.key?(kind)
        add(kind, feature)
      end
    end

    private def read_place(feature)
      rank = PLACES.index(feature.properties['kind'])
      name = feature.properties['name']
      @places << [rank, name, *pixels(feature.lines.first.first)] if rank && name.present?
    end

    private def read_street_name(feature)
      name = feature.properties['name']
      return if name.blank? || !STREETS.key?(feature.properties['kind'])

      feature.lines.each { |line| @street_names << [name, line.map { |point| pixels(point) }] }
    end

    private def pixels((x, y))
      [@left + (x * @size), @top + (y * @size)]
    end

    # Relative coordinates with one decimal place keep the file small, and so does skipping points that are too close
    private def add(key, feature)
      feature.lines.each do |line|
        points = line.map { |point| pixels(point).map { |value| value.round(1) } }
        next unless visible?(points)

        points = simplify(points)
        next if points.size < 2

        x, y = points.first
        path = @paths[key] << "M#{number(x)} #{number(y)}l"
        points.each_cons(2) { |(x1, y1), (x2, y2)| path << "#{number(x2 - x1)} #{number(y2 - y1)} " }
        path << 'z' if feature.type == :polygon
      end
    end

    private def visible?(points)
      (left, right), (top, bottom) = points.transpose.map(&:minmax)

      right >= 0 && bottom >= 0 && left <= @map.width && top <= @map.height
    end

    private def simplify(points)
      tolerance = @detailed ? 0.6 : 1.2
      last = points.first
      middle = points[1...-1].select do |point|
        far = (point[0] - last[0]).abs + (point[1] - last[1]).abs >= tolerance
        last = point if far
        far
      end

      [points.first, *middle, points.last]
    end

    private def number(value)
      format('%g', value.round(1))
    end

    private def path(key, attributes)
      %(<path #{attributes} d="#{@paths[key]}"/>) if @paths.key?(key)
    end

    private def stroke(key, color, width)
      path(key, %(fill="none" stroke="#{color}" stroke-width="#{width.round(1)}" stroke-linecap="round" stroke-linejoin="round"))
    end

    private def areas
      [
        path(:green, %(fill="#{COLORS[:green]}")),
        stroke(:river, COLORS[:water], 2),
        path(:water, %(fill="#{COLORS[:water]}")),
        path(:building, %(fill="#{COLORS[:building]}")),
        stroke(:rail, COLORS[:rail], 1)
      ].join
    end

    private def streets
      factor = @detailed ? 2.3 : 0.55
      edges = STREETS.map { |kind, width| stroke(kind, COLORS[:edge], (width * factor) + 1.6) } if @detailed

      [*edges, *STREETS.map { |kind, width| stroke(kind, COLORS[:street], width * factor) }].join
    end

    private def place_names
      done = Set.new
      @places.sort_by(&:first).filter_map do |rank, name, x, y|
        next if done.include?(name)

        city = rank < CITIES.size
        size = city ? 20 : 13
        width = name.length * size * LETTER
        next unless reserve([[x - (width / 2) - 6, y - size, x + (width / 2) + 6, y + 8]])

        done << name
        style = city ? %(font-size="20" font-weight="700" fill="#{COLORS[:title]}") : %(font-size="13" fill="#{COLORS[:text]}")
        %(<text x="#{x.round}" y="#{y.round}" #{style}>#{CGI.escapeHTML(name)}</text>)
      end.join
    end

    # Every name once, if possible in the middle of its longest piece of street
    private def street_names
      names = @street_names.sort_by { |_, line| -length(line) }
      done = Set.new
      names.filter_map do |name, line|
        next if done.include?(name)

        line = [0.5, 0.25, 0.75].lazy.filter_map { |part| space_for(name, line, part) }.first
        next unless line

        done << name
        line = line.reverse if line.first[0] > line.last[0]
        id = "s#{done.size}"
        points = line.map { |point| point.map { |value| number(value) }.join(' ') }.join('L')
        %(<path id="#{id}" fill="none" d="M#{points}"/><text dy="4" font-size="12" fill="#{COLORS[:text]}"><textPath href="##{id}" startOffset="50%">#{CGI.escapeHTML(name)}</textPath></text>)
      end.join
    end

    private def space_for(name, line, part)
      line = piece(line, (name.length * 12 * LETTER) + 8, part)
      line if line && !bent?(line) && reserve(line.map { |x, y| [x - 8, y - 8, x + 8, y + 8] })
    end

    private def length(line)
      line.each_cons(2).sum { |a, b| Math.hypot(b[0] - a[0], b[1] - a[1]) }
    end

    # A piece of a line with the given size, as points with a distance of about 8 pixels
    private def piece(line, size, part)
      total = length(line)
      return if total < size

      steps = (size / 8).ceil
      (0..steps).map { |step| point_at(line, ((total - size) * part) + (size * step / steps)) }
    end

    private def point_at(line, distance)
      line.each_cons(2) do |a, b|
        size = Math.hypot(b[0] - a[0], b[1] - a[1])
        return [a[0] + ((b[0] - a[0]) * distance / size), a[1] + ((b[1] - a[1]) * distance / size)] if distance <= size && size.positive?

        distance -= size
      end
      line.last
    end

    # Letters would run into each other in a narrow curve
    private def bent?(line)
      angles = line.each_cons(2).map { |a, b| Math.atan2(b[1] - a[1], b[0] - a[0]) }
      angles.each_cons(2).any? { |a, b| Math.cos(b - a) < 0.85 } || Math.cos(angles.last - angles.first) < 0.5
    end

    # Reserves the space for a text, unless it is taken or not completely on the map
    private def reserve(boxes)
      free = boxes.all? do |left, top, right, bottom|
        left >= 4 && top >= 4 && right <= @map.width - 4 && bottom <= @map.height - 4 &&
          @used.none? { |other| left < other[2] && right > other[0] && top < other[3] && bottom > other[1] }
      end
      @used.concat(boxes) if free
      free
    end

    # One file for both designs, so that it is only drawn and cached once
    private def dark
      colors = COLORS.flat_map { |name, color| %w[fill stroke].map { |type| %(svg:target [#{type}="#{color}"]{#{type}:#{DARK[name]}}) } }

      [*colors, "svg:target text{stroke:#{DARK[:ground]}}"].join
    end

    # An SVG within an <img> can't load any files, so the font has to be part of it
    private def font
      data = Rails.root.join('app/assets/fonts/raleway-latin.woff2').binread

      "@font-face{font-family:Raleway;font-weight:100 900;src:url(data:font/woff2;base64,#{Base64.strict_encode64(data)}) format('woff2')}"
    end
  end
end
# rubocop:enable Metrics
