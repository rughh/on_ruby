require 'spec_helper'

describe 'Locations', type: :request do
  describe 'GET /locations' do
    it 'only lists the places we met at', :aggregate_failures do
      create(:event, location: create(:location, name: 'Betahaus'))
      create(:location, name: 'Only a job')

      [false, true].each do |switched_on|
        allow(Whitelabel.label).to receive(:design_2026?).and_return(switched_on)
        get locations_path

        expect(response).to be_ok
        expect(response.body).to include('Betahaus')
        expect(response.body).not_to include('Only a job')
      end
    end
  end

  describe 'GET /locations/:id' do
    it 'renders the location' do
      location = create(:location)

      get location_path(location)

      expect(response).to be_ok
      expect(response.body).to include(location.name)
    end
  end

  describe 'maps' do
    let(:location) { create(:location) }

    before { stub_request(:get, %r{\Ahttps://vector\.openstreetmap\.org/}).to_return(body: vector_tile('ocean' => [[:polygon, {}, [[0, 0], [4096, 0], [4096, 4096]]]])) }

    it 'delivers them as pictures that everyone may cache', :aggregate_failures do
      create(:event, location:)

      [location_path(location, format: :svg), locations_path(format: :svg), recent_locations_path(format: :svg)].each do |path|
        get path

        expect(response).to be_ok
        expect(response.media_type).to eq('image/svg+xml')
        expect(response.headers['Cache-Control']).to include('public', 'max-age=604800')
        expect(response.headers['Set-Cookie']).to be_blank
        expect(response.body).to start_with('<svg')
      end
    end

    it 'has pins that fit to the picture, the home page only shows the last 24 months', :aggregate_failures do
      { 'Recent' => [1.month, 53.55, 9.99], 'Long ago' => [3.years, 53.62, 10.15], 'Never' => [nil, 53.45, 9.8] }.each do |name, (ago, lat, long)|
        place = create(:location, name:)
        place.update_columns(lat:, long:) # rubocop:disable Rails/SkipsModelValidations
        create(:event, name:, date: ago.ago, location: place) if ago
      end

      [false, true].each do |switched_on|
        allow(Whitelabel.label_for('hamburg')).to receive(:design_2026?).and_return(switched_on)
        { root_path => ['Recent'], locations_path => ['Recent', 'Long ago'] }.each do |path, names|
          get path
          page = Nokogiri::HTML(response.body)
          expect(page.css('.static-map__pin').pluck('title')).to match_array(names), path

          drawn = nil
          allow(StaticMap).to(receive(:for_locations).and_wrap_original { |original, *args| drawn = original.call(*args) })
          get page.at_css('.static-map img')[:src]
          expect(response).to be_ok
          expect(page.at_css('.static-map img')[:src]).to include(drawn.digest)
        end
      end
    end

    it 'shows a pin for every place of the last 24 months, not only for those in the list', :aggregate_failures do
      allow(Whitelabel.label_for('hamburg')).to receive(:design_2026?).and_return(true)
      6.times { |i| create(:event, name: "Meetup #{i}", date: ((4 * i) + 1).months.ago, location: create(:location, name: "Place #{i}")) }

      get root_path
      page = Nokogiri::HTML(response.body)
      expect(page.css('.places__list h3').size).to eq(4)
      expect(page.css('.places .static-map__pin').size).to eq(6)
    end

    it 'does not ask OpenStreetMap for anything we do not know', :aggregate_failures do
      [location_path('unknown-0', format: :svg), location_path(create(:virtual_location), format: :svg)].each do |path|
        get path

        expect(response).to be_not_found
      end
      expect(a_request(:get, /openstreetmap/)).not_to have_been_made
    end

    it 'is not cached if OpenStreetMap does not answer', :aggregate_failures do
      stub_request(:get, /openstreetmap/).to_timeout
      get location_path(location, format: :svg)

      expect(response).to have_http_status(:service_unavailable)
      expect(response.headers['Cache-Control']).not_to include('public')
    end

    it 'offers routes even if the address could not be found', :aggregate_failures do
      location.update_columns(lat: nil, long: nil) # rubocop:disable Rails/SkipsModelValidations

      [false, true].each do |design|
        allow(Whitelabel.label_for('hamburg')).to receive(:design_2026?).and_return(design)
        get location_path(location)

        expect(response.body).to include('maps.apple.com', 'google.com/maps')
        expect(response.body).not_to include('static-map')
      end
    end

    it 'offers routes to the address', :aggregate_failures do
      [event_path(create(:event, location:)), location_path(location)].each do |path|
        get path

        links = Nokogiri::HTML(response.body).css('.map-menu a[target=_blank]')
        expect(links.map(&:text)).to eq(['Google Maps', 'Apple Maps', 'OpenStreetMap']), path
        expect(links.pluck('href')).to all(end_with(ERB::Util.url_encode(location.address))), path
      end
    end

    it 'does not load anything from Google or Shields', :aggregate_failures do
      location.update!(wheelmap_id: '42')
      event = create(:event, location:)

      [root_path, event_path(event), locations_path, location_path(location)].each do |path|
        get path

        page = Nokogiri::HTML(response.body)
        expect(page.css('.static-map')).not_to be_empty, path
        sources = page.css('script[src], img[src]').pluck('src') + page.css('link[rel=stylesheet]').pluck('href')
        expect(sources.grep(/google|shields/)).to be_empty, path
      end
      expect(response.body).to include('https://wheelmap.org/nodes/42')
    end
  end
end
