require 'spec_helper'

describe MapHelper do
  let(:location) { create(:location, name: 'Ruby & Co', lat: 53.55, long: 9.99) }

  it 'shows the map of a location with a pin and the credit', :aggregate_failures do
    html = Nokogiri::HTML.fragment(helper.single_map(location))

    expect(html.at_css('img')[:src]).to match(%r{\A/locations/ruby-co-#{location.id}\.svg\?v=\h{8}\z})
    expect(html.css('span.static-map__pin').size).to eq(1)
    expect(html.text).to include('© OpenStreetMap')
  end

  it 'has a dark version in the 2026 design only', :aggregate_failures do
    dark = -> { Nokogiri::HTML.fragment(helper.single_map(location)).at_css('source') }
    expect(dark.call).to be_nil

    allow(Whitelabel.label).to receive(:design_2026?).and_return(true)
    expect(dark.call[:media]).to eq('(prefers-color-scheme: dark)')
    expect(dark.call[:srcset]).to match(/\.svg\?v=\h{8}#dark\z/)
  end

  it 'links the locations on the map of the community', :aggregate_failures do
    create(:location, lat: 53.6, long: 10.01)
    html = Nokogiri::HTML.fragment(helper.map([location]))

    expect(html.at_css('img')[:src]).to start_with('/locations.svg?v=')
    expect(html.css('a.static-map__pin').map { |pin| [pin[:href], pin['aria-label']] }).to eq([[helper.location_path(location), 'Ruby & Co']])
  end

  it 'shows nothing without an address', :aggregate_failures do
    expect(helper.single_map(nil)).to be_nil
    expect(helper.single_map(create(:virtual_location))).to be_nil
    expect(helper.map([])).to be_nil
  end
end
