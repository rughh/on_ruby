# frozen_string_literal: true

# Reads the few parts we need of a Mapbox Vector Tile, see https://github.com/mapbox/vector-tile-spec
# rubocop:disable Metrics
class VectorTile
  Feature = Data.define(:properties, :type, :lines)

  TYPES = { 1 => :point, 2 => :line, 3 => :polygon }.freeze
  VARINT = 0
  FIXED64 = 1
  BYTES = 2
  FIXED32 = 5

  def initialize(data)
    @layers = fields(data.b).filter_map { |number, value| value if number == 3 }.index_by { |layer| layer_name(layer) }
  end

  # Yields every feature of a layer, with coordinates from 0 to 1 within the tile
  def each(layer, &)
    Layer.new(@layers[layer]).each(&) if @layers.key?(layer)
  end

  module Reader
    private def fields(data)
      return to_enum(:fields, data).to_a unless block_given?

      position = 0
      while position < data.bytesize
        tag, position = varint(data, position)
        value, position =
          case tag & 7
          when VARINT then varint(data, position)
          when FIXED64 then [data.byteslice(position, 8), position + 8]
          when FIXED32 then [data.byteslice(position, 4), position + 4]
          when BYTES
            size, start = varint(data, position)
            [data.byteslice(start, size), start + size]
          else raise ArgumentError, 'not a vector tile'
          end
        yield tag >> 3, value
      end
    end

    private def varint(data, position)
      result = shift = 0
      loop do
        byte = data.getbyte(position) || raise(ArgumentError, 'vector tile is incomplete')
        position += 1
        result |= (byte & 0x7f) << shift
        return [result, position] if byte < 0x80

        shift += 7
      end
    end

    private def varints(data)
      position = 0
      result = []
      while position < data.bytesize
        value, position = varint(data, position)
        result << value
      end
      result
    end
  end
  include Reader

  private def layer_name(data)
    fields(data) { |number, value| return value.force_encoding(Encoding::UTF_8) if number == 1 }
  end

  class Layer
    include Reader

    def initialize(data)
      @features = []
      @keys = []
      @values = []
      @extent = 4096
      fields(data) do |number, value|
        case number
        when 2 then @features << value
        when 3 then @keys << value.force_encoding(Encoding::UTF_8)
        when 4 then @values << read_value(value)
        when 5 then @extent = value.to_f
        end
      end
    end

    def each
      @features.each do |data|
        tags = type = geometry = nil
        fields(data) do |number, value|
          case number
          when 2 then tags = value
          when 3 then type = TYPES[value]
          when 4 then geometry = value
          end
        end
        next unless geometry

        properties = varints(tags || '').each_slice(2).to_h { |key, value| [@keys[key], @values[value]] }
        yield Feature.new(properties:, type:, lines: lines(varints(geometry)))
      end
    end

    # Only texts and booleans are of interest
    private def read_value(data)
      number, value = fields(data).first
      case number
      when 1 then value.force_encoding(Encoding::UTF_8)
      when 7 then value == 1
      end
    end

    private def lines(commands)
      result = []
      x = y = index = 0
      while index < commands.size
        command = commands[index] & 7
        count = commands[index] >> 3
        index += 1
        next if command == 7 # close path, the caller knows that from the type

        count.times do
          x += zigzag(commands[index])
          y += zigzag(commands[index + 1])
          index += 2
          result << [] if command == 1
          result.last << [x / @extent, y / @extent]
        end
      end
      result
    end

    private def zigzag(value)
      (value >> 1) ^ -(value & 1)
    end
  end
end
# rubocop:enable Metrics
