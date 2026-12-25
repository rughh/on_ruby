# Writes small vector tiles, so that no spec needs data from OpenStreetMap
# rubocop:disable Metrics
module VectorTileHelper
  TYPES = { point: 1, line: 2, polygon: 3 }.freeze

  # layers: { 'streets' => [[:line, { 'kind' => 'primary' }, [[0, 0], [4096, 4096]]]] }
  def vector_tile(layers)
    layers.map { |name, features| bytes(3, layer(name, features)) }.join
  end

  private def layer(name, features)
    pairs = features.flat_map { |_, properties, _| properties.to_a }.uniq
    keys = pairs.map(&:first).uniq
    values = pairs.map(&:last).uniq

    [
      bytes(1, name.b),
      *features.map { |type, properties, points| bytes(2, feature(TYPES[type], properties.flat_map { |key, value| [keys.index(key), values.index(value)] }, type, points)) },
      *keys.map { |key| bytes(3, key.b) },
      *values.map { |value| bytes(4, value == true ? "\x38\x01".b : bytes(1, value.b)) },
      number(5, 4096), number(15, 2)
    ].join
  end

  private def feature(id, tags, type, points)
    x = y = 0
    moves = points.map do |px, py|
      move = [px - x, py - y].map { |value| (value << 1) ^ (value >> 63) }
      x = px
      y = py
      move
    end
    commands = [9, *moves.first]
    commands.push(((moves.size - 1) << 3) | 2, *moves.drop(1).flatten) if moves.many?
    commands << 15 if type == :polygon

    bytes(2, tags.map { |tag| varint(tag) }.join) + number(3, id) + bytes(4, commands.map { |command| varint(command) }.join)
  end

  private def bytes(field, data) = varint((field << 3) | 2) + varint(data.bytesize) + data.b

  private def number(field, value) = varint(field << 3) + varint(value)

  private def varint(value)
    result = +''.b
    while value > 0x7f
      result << ((value & 0x7f) | 0x80)
      value >>= 7
    end
    result << value
  end
end
# rubocop:enable Metrics

RSpec.configure do |config|
  config.include VectorTileHelper
  config.before { StaticMap.cache = ActiveSupport::Cache::MemoryStore.new }
end
