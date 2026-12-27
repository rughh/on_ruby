require 'spec_helper'

describe StaticMap do
  let(:center) { { lat: 53.56, long: 9.96, zoom: 12 } }
  let(:map) { described_class.new(lat: 53.5442, long: 9.9955, **described_class::LOCATION) }
  let(:tiles) { %r{\Ahttps://vector\.openstreetmap\.org/shortbread_v1/14/\d+/\d+\.mvt\z} }

  def location(lat, long, **) = build(:location, lat:, long:, **)

  describe '.for_locations' do
    it 'shows all locations in the part that is visible on every screen', :aggregate_failures do
      locations = [location(53.61, 9.9), location(53.5, 10.05)]
      map = described_class.for_locations(locations, center:)

      locations.each do |location|
        x, y = map.position(location.lat, location.long)
        expect(x).to be_between(360, 760)
        expect(y).to be_between(130, 470)
      end
    end

    it 'ignores a location that is far away' do
      near = location(53.55, 9.99)

      expect(described_class.for_locations([near, location(0.5, 100)], center:).key).to eq(described_class.for_locations([near], center:).key)
    end

    it 'does not depend on a correct center' do
      expect(described_class.for_locations([location(59.43, 24.75)], center: { lat: 59.2, long: 24.3, zoom: 14 })).to have_attributes(zoom: 12.5)
    end

    it 'needs a location with an address' do
      expect(described_class.for_locations([location(nil, nil), build(:virtual_location)], center:)).to be_nil
    end
  end

  describe '#to_svg' do
    let(:tile) do
      vector_tile(
        'streets' => [[:line, { 'kind' => 'primary' }, [[0, 0], [4096, 4096]]]],
        'ocean' => [[:polygon, {}, [[0, 0], [4096, 0], [4096, 4096]]]],
        # In several places, so that the cutout contains at least one of them
        'place_labels' => (512..3584).step(1024).to_a.repeated_permutation(2).map { |point| [:point, { 'kind' => 'quarter', 'name' => '<script>Hafen & City' }, [point]] },
        'street_labels' => (0..4096).step(256).map { |row| [:line, { 'kind' => 'primary', 'name' => 'Brook' }, [[0, row], [4096, row]]] }
      )
    end

    it 'draws streets, areas and every name once', :aggregate_failures do
      stub_request(:get, tiles).to_return(body: tile)
      document = Nokogiri::XML(map.to_svg, &:strict)

      expect(document.css('text').map(&:text)).to eq(['<script>Hafen & City', 'Brook'])
      expect(document.css('path[fill="#cfdbe0"]').size).to eq(1)
      expect(document.css('path[stroke="#fff"]').size).to eq(1)
      expect(document.root[:id]).to eq('dark')
      expect(document.at_css('style').text).to include('svg:target [fill="#cfdbe0"]{fill:#1f4a61}')
    end

    it 'downloads every tile only once and says who we are', :aggregate_failures do
      request = stub_request(:get, tiles).with(headers: { 'User-Agent' => /onruby\.eu/ }).to_return(body: tile)
      svg = map.to_svg
      count = WebMock::RequestRegistry.instance.times_executed(request.request_pattern)

      expect(count).to be_between(1, 6)
      expect(map.to_svg).to eq(svg)
      expect(request).to have_been_requested.times(count)
    end

    it 'lets only a few requests wait while a map is drawn' do
      stub_request(:get, tiles).to_return do
        sleep 0.1
        { body: tile }
      end
      results = Array.new(8) { Thread.new { map.to_svg } }.map(&:value)

      expect(results.compact.size).to eq(3)
    end

    it 'waits after a failure', :aggregate_failures do
      [{ status: 503 }, { body: '<html>blocked</html>' }].each do |response|
        described_class.cache.clear
        request = stub_request(:get, tiles).to_return(**response)
        WebMock.reset_executed_requests!

        3.times { expect(map.to_svg).to be_nil }
        expect(request).to have_been_requested.once

        travel(described_class::RETRY_AFTER + 1.second) { map.to_svg }
        expect(request).to have_been_requested.twice
      end
    end
  end
end
