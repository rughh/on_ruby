require 'spec_helper'

describe 'Events', type: :request do
  describe 'GET /events' do
    let!(:event) { create(:event) }

    it 'lists the events' do
      get events_path

      expect(response).to be_ok
      expect(response.body).to include(event.name)
    end

    it 'renders json' do
      get events_path(format: :json)

      expect(response.headers['Content-Type']).to eql('application/json; charset=utf-8')
      expect(JSON.parse(response.body).size).to eq(1)
    end

    it 'renders xml' do
      get events_path(format: :xml)

      expect(response.headers['Content-Type']).to eql('application/xml; charset=utf-8')
      expect(response.body).to match(/rss/)
    end

    it 'renders json-ld' do
      get events_path(format: :jsonld)

      expect(response.headers['Content-Type']).to eql('application/ld+json; charset=utf-8')
      expect(JSON.parse(response.body)).to include('@type' => 'ItemList', 'numberOfItems' => 1)
    end

    it 'negotiates json-ld via the accept header' do
      get events_path, headers: { 'Accept' => 'application/ld+json' }

      expect(response.media_type).to eql('application/ld+json')
    end
  end

  describe 'GET /events/:id' do
    let!(:event) { create(:full_event) }

    it 'shows the event' do
      get event_path(event)

      expect(response).to be_ok
      expect(response.body).to include(event.name)
    end

    it 'embeds json-ld in the page head' do
      get event_path(event)

      script = Nokogiri::HTML(response.body).at('head script[type="application/ld+json"]')
      expect(JSON.parse(script.text)).to include('@type' => 'Event', 'name' => event.name)
    end

    it 'renders ical' do
      get event_path(event, format: :ics)

      expect(response.headers['Content-Type']).to eql('text/calendar; charset=utf-8')
      expect(response.body).to match('VCALENDAR')
    end

    it 'renders json-ld' do
      get event_path(event, format: :jsonld)

      expect(response.headers['Content-Type']).to eql('application/ld+json; charset=utf-8')
      json = JSON.parse(response.body)
      expect(json).to include('@context' => 'https://schema.org', '@type' => 'Event', 'name' => event.name)
      expect(json['subEvent'].size).to eq(1)
      expect(json['subjectOf'].size).to eq(1)
    end

    it 'renders the full json representation' do
      get event_path(event, format: :json)

      expect(response.headers['Content-Type']).to eql('application/json; charset=utf-8')
      json = JSON.parse(response.body)

      participants_hash = event.participants.map do |p|
        { 'id' => p.id, 'user_id' => p.user_id, 'event_id' => p.event_id }
      end
      materials_hash = event.materials.map do |m|
        { 'id' => m.id, 'name' => m.name, 'url' => m.url, 'event_id' => m.event_id, 'user_id' => m.user_id }
      end
      topics_hash = event.topics.map do |t|
        {
          'id' => t.id,
          'event_id' => t.event_id,
          'user_id' => t.user_id,
          'name' => t.name,
          'description' => t.description,
          'user' => {
            'id' => t.user.id,
            'nickname' => t.user.nickname,
            'name' => t.user.name,
            'image' => t.user.image,
            'url' => t.user.url,
            'github' => t.user.github,
            'freelancer' => t.user.freelancer,
            'available' => t.user.available,
          },
        }
      end

      expect(json).to eql(
        'id' => event.id,
        'name' => event.name,
        'description' => event.description,
        'date' => event.date.strftime('%Y-%m-%dT%H:%M:%S.%L%:z'),
        'location_id' => event.location_id,
        'user_id' => event.user_id,
        'participants' => participants_hash,
        'topics' => topics_hash,
        'materials' => materials_hash,
        'location' => {
          'id' => event.location.id,
          'name' => event.location.name,
          'url' => event.location.url,
          'city' => event.location.city,
          'street' => event.location.street,
          'house_number' => event.location.house_number,
          'zip' => event.location.zip,
          'wheelmap_id' => event.location.wheelmap_id,
          'virtual' => event.location.virtual,
        }
      )
    end
  end

  describe 'the information for attendees' do
    let(:event) { create(:event, attendee_information: 'Door code 1234') }

    def sees_information?
      [false, true].map do |design|
        allow(Whitelabel.label_for('hamburg')).to receive(:design_2026?).and_return(design)
        get event_path(event)
        visible = response.body.include?('Door code 1234')
        expect(response.body.include?(I18n.t('show.attend_to_view_attendees_information'))).to be(!visible)
        visible
      end
    end

    it 'is hidden from visitors and from people who are not coming', :aggregate_failures do
      expect(sees_information?).to eq([false, false])

      login_as(create(:user))
      expect(sees_information?).to eq([false, false])
    end

    it 'is visible for people who are coming' do
      login_as(create(:participant, event:).user)

      expect(sees_information?).to eq([true, true])
    end

    it 'is visible for the host' do
      login_as(event.user)

      expect(sees_information?).to eq([true, true])
    end

    it 'is visible for admins', :aggregate_failures do
      login_as(create(:user, admin: true))

      expect(sees_information?).to eq([true, true])
    end
  end
end
