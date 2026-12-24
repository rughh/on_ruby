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
  end
end
