require 'spec_helper'

describe 'Labels' do
  context 'GET /' do
    before do
      host! 'www.onruby.test'
    end

    it 'works!' do
      get '/'
      expect(response).to be_ok
    end

    it 'also shows the communities without www', :aggregate_failures do
      %w[onruby.de onruby.eu].each do |domain|
        host! domain
        get '/'

        expect(response).to be_ok
        expect(response.body).to include('Hamburg on Ruby', 'Madrid.rb', 'Dresden.rb')
      end
    end

    it 'also works for mobile devices' do
      get '/?mobile=1'
      expect(response).to be_ok
    end

    it 'lists only the ids and addresses of the enabled communities as json' do
      get '/', headers: { 'Accept' => 'application/json' }

      expect(response.parsed_body).to eq(
        Whitelabel.labels.select(&:enabled?).map { |label| { 'label_id' => label.label_id, 'canonical_url' => label.canonical_url } }
      )
    end
  end
end
