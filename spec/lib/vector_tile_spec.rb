require 'spec_helper'

describe VectorTile do
  it 'reads the properties and coordinates of a layer', :aggregate_failures do
    data = vector_tile(
      'streets' => [[:line, { 'kind' => 'primary', 'tunnel' => true }, [[0, 0], [4096, 2048], [1024, 4096]]]],
      'land' => [[:polygon, { 'kind' => 'park' }, [[0, 0], [4096, 0], [4096, 4096]]]],
      'place_labels' => [[:point, { 'name' => 'Málaga' }, [[-1024, 5120]]]]
    )
    tile = described_class.new(data)

    expect(tile.enum_for(:each, 'streets').to_a).to eq([described_class::Feature.new(properties: { 'kind' => 'primary', 'tunnel' => true }, type: :line, lines: [[[0, 0], [1, 0.5], [0.25, 1]]])])
    expect(tile.enum_for(:each, 'land').first.type).to eq(:polygon)
    expect(tile.enum_for(:each, 'place_labels').first).to have_attributes(properties: { 'name' => 'Málaga' }, lines: [[[-0.25, 1.25]]])
    expect(tile.enum_for(:each, 'unknown').to_a).to be_empty
  end

  it 'refuses anything else', :aggregate_failures do
    expect { described_class.new('<html>Sorry</html>') }.to raise_error(ArgumentError)
    expect(described_class.new('').enum_for(:each, 'streets').to_a).to be_empty
  end
end
