require 'spec_helper'

describe 'Design 2026', type: :request do
  let(:marker) { 'design_2026' }

  def get_home(**params)
    get root_url(subdomain: 'hamburg', **params)
    expect(response).to be_ok
    response.body
  end

  # A community in whitelabel.yml with "design_2026: true"
  def switch_on(label = Whitelabel.label_for('hamburg'))
    allow(label).to receive(:design_2026?).and_return(true)
  end

  it 'keeps the old design for visitors' do
    expect(get_home).not_to include(marker)
  end

  it 'keeps the old design for users' do
    sign_in_via_github

    expect(get_home).not_to include(marker)
  end

  it 'keeps the old design for admins' do
    sign_in_via_github(admin: true, super_admin: true)

    expect(get_home).not_to include(marker)
  end

  it 'switches one community at a time', :aggregate_failures do
    switch_on

    expect(get_home).to include(marker)
    get root_url(subdomain: 'berlin')
    expect(response.body).not_to include(marker)
  end

  context 'with the switch on' do
    before do
      switch_on
      sign_in_via_github(admin: true, super_admin: true)
    end

    it 'shows the new design without a scheduled event', :aggregate_failures do
      body = get_home(locale: 'en')

      expect(body).to include(marker, 'Hamburg on Ruby', 'Propose a talk', 'Offer a location')
      expect(body).not_to include('class="details"')
    end

    it 'attaches the details of a scheduled event', :aggregate_failures do
      location = create(:location, street: 'Bärenweg', house_number: '1', zip: '20457', city: 'Hamburg')
      event = create(:event, date: 2.days.from_now, location:, description: "Hello\n\n# The evening\n\n* 19:00 Doors open")
      create(:topic, event:, name: 'Forking Rails')
      create(:participant, event:, user: create(:user, name: 'Ada'))

      body = get_home(locale: 'en')

      expect(body).to include('<h1>The evening</h1>', '<li>19:00 Doors open</li>', 'Forking Rails', 'Ada')
      expect(body).to include('One person is coming', event_path(event, format: :ics))
      expect(body).to include('destination=B%C3%A4renweg%201%2C%2020457%20Hamburg')
    end

    it 'copes with events without location or with a virtual one', :aggregate_failures do
      event = create(:event, date: 2.days.from_now, location: nil)
      expect(get_home(locale: 'en')).to include('Still looking for a location!')

      event.update!(location: create(:virtual_location, name: 'Jitsi'))
      expect(get_home(locale: 'en')).to include('Jitsi')
      expect(response.body).not_to include('Get directions')
    end

    it 'links speakers and venues', :aggregate_failures do
      speaker = create(:user, name: 'Ada <b>L.</b>')
      location = create(:location, name: 'Betahaus')
      create(:topic, event: create(:event, date: 10.days.ago, location:), user: speaker)
      create(:topic, user: speaker, event: nil, proposal_type: 'proposal')

      name = 'Ada &lt;b&gt;L.&lt;/b&gt;'
      expect(get_home(locale: 'en')).to include(
        %(<a href="#{user_path(speaker)}">#{name}</a>\n),
        %(<a href="#{user_path(speaker)}">#{name}</a> wants to give this talk),
        %(<a href="#{location_path(location)}">Betahaus</a>)
      )
    end

    it 'outlines the logo unless the community turned it off', :aggregate_failures do
      expect(get_home).to include('class="hero__logo"')

      switch_on(Whitelabel.label_for('madridrb'))
      host! 'madridrb.onruby.test'
      sign_in_via_github
      get root_url

      expect(response.body).to include('class="hero__logo hero__logo--outline"')
    end

    it 'shows the date of the next event on a 24 hour clock', :aggregate_failures do
      travel_to Time.zone.local(2027, 1, 4, 12) do
        create(:event, date: Time.zone.local(2027, 1, 13, 19))

        expect(get_home(locale: 'en')).to include('13 Jan 19:00')
        expect(get_home(locale: 'de')).to include('13. Januar, 19:00 Uhr')
      end
    end

    it 'escapes the shortened talk descriptions' do
      create(:topic, event: create(:event, date: 10.days.ago), description: '&lt;script&gt;alert(1)&lt;/script&gt;')

      expect(get_home).not_to include('<script>alert(1)')
    end

    it 'lists recent meetups with their talks', :aggregate_failures do
      event = create(:event, name: 'June meetup', date: 10.days.ago, limit: 20)
      create(:topic, event:, name: 'Encryption in Rails', description: 'A **bold** move')
      create(:participant, event:)

      body = get_home(locale: 'en')

      expect(body).to include('Encryption in Rails', 'A bold move', '1 of 20 seats')
      expect(body).to include(%(<h3><a href="#{event_path(event)}">June meetup</a></h3>))
    end
  end

  describe 'events' do
    let(:event) { create(:event, name: 'Forking Rails', date: 3.days.from_now, limit: 20, description: "# Hi\n\nWelcome") }

    it 'keeps the old design for admins', :aggregate_failures do
      sign_in_via_github(admin: true)

      [event_url(event, subdomain: 'hamburg'), events_url(subdomain: 'hamburg')].each do |url|
        get url
        expect(response).to be_ok
        expect(response.body).not_to include(marker)
      end
    end

    context 'with the switch on' do
      before do
        switch_on
        sign_in_via_github(admin: true, super_admin: true)
      end

      it 'shows an upcoming event', :aggregate_failures do
        create(:participant, event:)
        create(:material, event:, name: 'Slides')
        get event_url(event, subdomain: 'hamburg', locale: 'en')

        expect(response.body).to include(marker, '<h1>Forking Rails</h1>', 'One person is coming', '1 of 20 seats', 'Slides', 'button--red')
        expect(response.body).to include('application/ld+json')
      end

      it 'copes with an event whose host deleted the profile', :aggregate_failures do
        get event_url(event, subdomain: 'hamburg', locale: 'en')
        expect(response.body).to include('Hosted by')

        event.user = nil
        event.save!(validate: false)
        get event_url(event, subdomain: 'hamburg', locale: 'en')
        expect(response).to be_ok
        expect(response.body).not_to include('Hosted by')
      end

      it 'offers no participation for a past event', :aggregate_failures do
        event.update!(date: Time.zone.local(2026, 6, 10, 19))
        create(:participant, event:)
        get event_url(event, subdomain: 'hamburg', locale: 'en')

        expect(response.body).to include('10.06.2026 at 19:00', 'One person was there')
        expect(response.body).not_to include('class="button')
      end

      it 'offers to subscribe to all events', :aggregate_failures do
        [root_url(subdomain: 'hamburg'), events_url(subdomain: 'hamburg'), event_url(event, subdomain: 'hamburg')].each do |url|
          get url
          page = Nokogiri::HTML(response.body)

          expect(page.css('.menu--text a[href^="webcal://"][href$="/events.ics"]').size).to eq(1), url
          expect(page.at_css('.menu--text [data-copy]')['data-copy']).to end_with('/events.ics')
        end
      end

      it 'offers to add a single event to the calendar', :aggregate_failures do
        event.update!(date: Time.utc(2027, 1, 13, 18), location: create(:location, name: 'Ruby & Co', street: 'Weg', house_number: 1, zip: 20_000, city: 'Hamburg'))
        get event_url(event, subdomain: 'hamburg')

        page = Nokogiri::HTML(response.body)
        google = URI.parse(page.at_css('a[href*="action=TEMPLATE"]')[:href])
        expect(page.css(".menu--text a[href='#{event_path(event, format: :ics)}']").size).to eq(1)
        expect(Rack::Utils.parse_query(google.query)).to include(
          'text' => 'Forking Rails',
          'dates' => '20270113T180000Z/20270113T200000Z',
          'location' => 'Ruby & Co, Weg 1, 20000 Hamburg'
        )
      end

      it 'lists all events page by page', :aggregate_failures do
        create_list(:event, Kaminari.config.default_per_page + 1)
        get events_url(subdomain: 'hamburg', locale: 'en')

        expect(response.body).to include(marker, 'class="meetups"', 'aria-current="page"', 'rel="next"')
        expect(response.body).not_to include('page-link')
      end

      it 'still delivers the feeds', :aggregate_failures do
        event

        %i[xml json ics jsonld].each do |format|
          get events_url(subdomain: 'hamburg', format:)
          expect(response).to be_ok
          expect(response.body).not_to include('<html')
        end
      end
    end
  end

  describe 'the topic, person and location pages' do
    let(:speaker) { create(:user, name: 'Ada Example', github: 'ada') }
    let(:location) { create(:location, name: 'Ruby Office') }
    let(:event) { create(:event, location:, user: speaker, date: Time.zone.local(2026, 6, 10, 19)) }
    let(:topic) { create(:topic, name: 'Forking <Rails>', event:, user: speaker) }
    let(:urls) do
      [
        topics_url, topic_url(topic), users_url, user_url(speaker),
        locations_url, location_url(location), none_locations_url
      ]
    end

    before { host! 'hamburg.onruby.localhost' }

    it 'keeps the old design for normal admins' do
      sign_in_via_github(admin: true)

      urls.each do |url|
        get url
        expect(response).to be_ok
        expect(response.body).not_to include(marker)
      end
    end

    context 'with the switch on' do
      before do
        switch_on
        sign_in_via_github(admin: true, super_admin: true)
      end

      it 'renders every page in every language', :aggregate_failures do
        create(:participant, event:, user: speaker)
        create(:like, topic:, user: create(:user))

        urls.product(I18n.available_locales).each do |url, locale|
          get url, params: { locale: }
          follow_redirect!

          expect(response).to be_ok, "#{url} #{locale}"
          expect(response.body).to include(marker), "#{url} #{locale}"
          expect(response.body).not_to match(/translation[_ ]missing/i), "#{url} #{locale}"
          expect(response.body.scan('<h1').size).to eq(1), "#{url} #{locale}"
        end
      end

      it 'shows a topic with its likes', :aggregate_failures do
        get topic_url(topic, locale: 'en')
        expect(response.body).to include('Forking &lt;Rails&gt;', 'No likes yet', 'Like</button>', '10.06.2026 at 19:00')

        create(:like, topic:, user: User.find_by!(super_admin: true))
        get topic_url(topic, locale: 'en')
        expect(response.body).to include('One person likes this', 'Unlike</button>')
      end

      it 'shows a person', :aggregate_failures do
        topic
        get user_url(speaker, locale: 'en')

        expect(response.body).to include('Ada Example', 'https://github.com/ada', 'Hosted meetups', 'June 10, 2026')
        expect(response.body).not_to include(edit_user_path(speaker))
      end

      it 'shows the latest 12 meetups of a person and no likes', :aggregate_failures do
        create(:like, topic: create(:topic, name: 'Liked talk'), user: speaker)
        events = Array.new(13) { |index| create(:event, date: Time.zone.local(2025, 1, 1, 19) + index.months) }
        events.each { |event| create(:participant, event:, user: speaker) }
        get user_url(speaker, locale: 'en')

        links = Nokogiri::HTML(response.body).css('.page__section .grid a').pluck('href')
        expect(links).to eq(events.last(12).reverse.map { |event| event_path(event) })
        expect(response.body).to include('The latest 12 of 13')
        expect(response.body).not_to include('Liked talk')
      end

      it 'shows a virtual location without a map', :aggregate_failures do
        get location_url(create(:virtual_location), locale: 'en')

        expect(response.body).to include(marker, 'Virtual Location')
        expect(response.body).not_to include('static-map')
      end
    end
  end

  describe 'the forms' do
    before { host! 'hamburg.onruby.localhost' }

    it 'keeps the old design for normal admins', :aggregate_failures do
      sign_in_via_github(admin: true)
      user = User.find_by!(admin: true)

      [new_topic_url, edit_topic_url(create(:topic, user:)), edit_user_url(user), login_url, email_url].each do |url|
        get url
        expect(response).to be_ok, url
        expect(response.body).not_to include(marker), url
      end
    end

    context 'with the switch on' do
      let(:user) { User.find_by!(super_admin: true) }

      before do
        switch_on
        sign_in_via_github(admin: true, super_admin: true)
      end

      it 'renders every form in every language', :aggregate_failures do
        urls = [new_topic_url, edit_topic_url(create(:topic, user:)), edit_user_url(user), login_url, email_url]

        urls.product(I18n.available_locales).each do |url, locale|
          get url, params: { locale: }
          follow_redirect!

          expect(response).to be_ok, "#{url} #{locale}"
          expect(response.body).to include(marker), "#{url} #{locale}"
          expect(response.body).not_to match(/translation[_ ]missing/i), "#{url} #{locale}"

          page = Nokogiri::HTML(response.body)
          labels = page.css('label').pluck('for')
          expect(page.css('input:not([type=hidden]), textarea').pluck('id') - labels).to be_empty, "#{url} #{locale}"
        end
      end

      it 'sends the same fields as the old forms', :aggregate_failures do
        get new_topic_url
        expect(field_names).to match_array(%w[topic[proposal_type] topic[name] topic[description]])

        get edit_user_url(user)
        expect(field_names).to match_array(%w[name email description url linkedin freelancer available hide_jobs public_profile].map { |name| "user[#{name}]" })
      end

      it 'keeps the address after a failed email login', :aggregate_failures do
        post email_login_url, params: { email: 'ada@example' }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include(marker, 'value="ada@example"', I18n.t('email_auth.invalid_email', locale: :de))
      end

      it 'asks for a missing name' do
        user.update!(name: User::EMPTY_NAME)
        get edit_user_url(user, locale: 'en')

        expect(response.body).to include('Please tell us your name.', 'aria-invalid="true"')
      end

      def field_names
        Nokogiri::HTML(response.body).css('main form.form').css('input, textarea').pluck('name').uniq - %w[_method authenticity_token]
      end
    end
  end

  describe 'the landing page' do
    before { host! 'www.onruby.test' }

    it 'follows the first community that switches', :aggregate_failures do
      get labels_path
      expect(response.body).not_to include(marker)

      switch_on(Whitelabel.label_for('berlin'))
      get labels_path
      expect(response.body).to include(marker)
    end

    context 'with the switch on' do
      before { switch_on }

      it 'shows every community in every language', :aggregate_failures do
        I18n.available_locales.each do |locale|
          get labels_path(locale:)

          expect(response).to be_ok, locale.to_s
          expect(response.body).to include(marker, %(rel="canonical" href="http://www.onruby.eu/#{locale}")), locale.to_s
          expect(response.body).not_to match(/translation[_ ]missing/i), locale.to_s

          page = Nokogiri::HTML(response.body)
          expect(page.css('.community__logo').size).to eq(Whitelabel.labels.count(&:enabled?))
          expect(page.css('.community__rhythm').map(&:text)).to all(be_present)
          expect(page.css('.community h3').text).to include('Hamburg on Ruby', 'Tallinn Ruby Usergroup')
        end
      end

      it 'only lists the next regular dates if nothing is planned', :aggregate_failures do
        travel_to Time.zone.local(2027, 1, 2, 12) do
          get labels_path(locale: 'en')
        end

        expect(response.body).not_to include('Upcoming meetups')
        expect(Nokogiri::HTML(response.body).css('.dates .date--regular').map(&:text)).to eq(['Jan 07', 'Jan 13', 'Jan 21', 'Jan 26'])
      end

      it 'lists planned events of all communities apart from the regular dates', :aggregate_failures do
        madrid, tallinn = Whitelabel.with_label(Whitelabel.labels.first) do
          create(:event, label: 'hamburg', date: Time.utc(2026, 12, 9, 18))
          create(:event, label: 'saar', date: Time.utc(2027, 1, 8, 18))
          event = create(:event, label: 'madridrb', date: Time.utc(2027, 1, 14, 18), location: create(:location, label: 'madridrb', name: 'Ruby Office'))
          create(:topic, label: 'madridrb', event:, name: 'Forking <Rails>', user: create(:user, name: 'Ada Example'))

          [event, create(:event, label: 'tallinn_rug', date: Time.utc(2027, 1, 28, 16), location: nil)]
        end

        travel_to(Time.utc(2027, 1, 2, 12)) { get labels_path(locale: 'en') }

        upcoming, regular = Nokogiri::HTML(response.body).css('.dates section').to_a
        expect(upcoming.css('.date').map(&:text)).to eq(['Jan 14', 'Jan 28'])
        expect(upcoming.text).to include('Ruby Office', 'Forking <Rails>', 'Ada Example', '19:00', '18:00')
        expect(upcoming.css('h3 a').pluck('href').map { |href| URI.parse(href).path }).to eq([event_path(madrid), event_path(tallinn)])
        expect(regular.css('h3').map(&:text)).to eq(['RUG::B', 'Hamburg on Ruby', 'Leipzig on Rails', 'Andalucia.rb'])
      end
    end
  end

  it 'has a menu with all sections and languages for phones', :aggregate_failures do
    switch_on
    get events_path

    menu = Nokogiri::HTML(response.body).at_css('nav details.narrow-only')
    expect(menu.at_css('summary').text).to eq('Menü')
    expect(menu.css('a').map(&:text)).to eq(%w[Treffen Themen Leute Orte Deutsch English Español Polski])
    expect(menu.css('a').pluck('href').last(4)).to eq(%w[/de/events /en/events /es/events /pl/events])
  end

  describe 'the home page' do
    before { switch_on }

    it 'shows the last three events' do
      4.times { |i| create(:event, name: "Meetup #{i}", date: (i + 1).weeks.ago) }

      names = Nokogiri::HTML(get_home).css('#events .meetups h3').map(&:text)
      expect(names).to eq(['Meetup 0', 'Meetup 1', 'Meetup 2'])
    end

    it 'has the links to the full lists next to the titles' do
      create(:event, date: 1.week.ago, location: create(:location))

      heads = Nokogiri::HTML(get_home).css('.section-head').to_h { |head| [head.at_css('h2')[:id], head.css('a').pluck('href')] }
      expect(heads).to eq('events-heading' => %w[/events], 'locations-heading' => %w[/locations/none], 'people-heading' => %w[/users])
    end

    it 'links to the other locations when there are more than shown', :aggregate_failures do
      5.times { |i| create(:event, name: "Meetup #{i}", date: (i + 1).weeks.ago, location: create(:location, name: "Place #{i}")) }
      list = -> { Nokogiri::HTML(get_home).css('.places__list li a').to_h { |link| [link.text, link[:href]] } }

      expect(list.call.keys).to eq(['Place 0', 'Place 1', 'Place 2', 'Place 3', 'und weitere …'])
      expect(list.call['und weitere …']).to eq('/locations')

      Event.find_by!(name: 'Meetup 4').destroy!
      expect(list.call.keys).to eq(['Place 0', 'Place 1', 'Place 2', 'Place 3'])
    end

    it 'uses the logo that a sponsor has for the dark design', :aggregate_failures do
      helper = ApplicationController.helpers
      sponsor = { name: 'AppSignal', banner: 'appsignal.png' }

      allow(helper).to receive(:asset_file_exists?).and_return(false)
      expect(helper.sponsor_logo('hamburg', sponsor)).to start_with('<img').and include('class="on-light"')

      allow(helper).to receive(:asset_file_exists?).with('labels/hamburg/sponsors/appsignal-dark.svg').and_return(true)
      allow(helper).to receive(:image_path).with('labels/hamburg/sponsors/appsignal-dark.svg').and_return('/dark.svg')
      expect(helper.sponsor_logo('hamburg', sponsor)).to start_with('<picture><source srcset="/dark.svg" media="(prefers-color-scheme: dark)">')
    end

    it 'leaves out descriptions that say nothing', :aggregate_failures do
      event = create(:event, date: 1.week.ago, description: '-')
      topic = create(:topic, event: create(:event, date: 2.weeks.ago), description: ' - ')
      create(:event, date: 3.weeks.ago, description: 'C++')

      texts = Nokogiri::HTML(get_home).css('.meetups__event p').map(&:text)
      expect(texts).to eq(['C++'])

      [event_path(event), topic_path(topic)].each do |path|
        get path
        expect(Nokogiri::HTML(response.body).css('.details__body .markdown')).to be_empty, path
      end
    end
  end

  describe 'the footer' do
    let(:friends) { Nokogiri::HTML(response.body).css('footer nav[aria-labelledby=friends] a') }
    let(:communities) { Nokogiri::HTML(response.body).css('footer nav[aria-labelledby=other-communities] a') }

    it 'shows how to get in touch', :aggregate_failures do
      switch_on
      get events_path
      contact = Nokogiri::HTML(response.body).css('footer nav[aria-labelledby=contact] a')

      expect(contact.map(&:text)).to eq(%w[Discord Bluesky E-Mail Mailingliste GitHub])
      expect(contact.pluck('href')).to include('mailto:hamburg@onruby.de')
      expect(Nokogiri::HTML(response.body).css('footer a').map(&:text)).to include('Code of Conduct')
    end

    it 'links to friends and to the other active communities', :aggregate_failures do
      switch_on
      get events_path

      expect(friends.map(&:text)).to eq(%w[HH.js Cocoaheads])
      expect(communities.map(&:text)).to eq(['Berlin', 'Leipzig', 'Madrid', 'Sevilla, Málaga', 'Dresden', 'Tallinn'])
    end

    it 'links to those who help all communities, on the overview too', :aggregate_failures do
      switch_on
      [events_path, 'http://www.onruby.test/'].each do |url|
        get url
        links = Nokogiri::HTML(response.body).css('footer nav[aria-labelledby=community-support] a')

        expect(links.map(&:text)).to eq(['Ruby Berlin e.V.', 'BOOT - Best Of Open Technologies e.V.', 'RubyEvents.org']), url
      end
    end

    it 'has no friends when a community has none', :aggregate_failures do
      switch_on(Whitelabel.label_for('leipzig'))
      host! 'leipzig.onruby.test'
      get events_path

      expect(friends).to be_empty
      expect(communities.map(&:text)).to include('Hamburg')
    end
  end

  describe 'the navigation' do
    let(:sections) { Nokogiri::HTML(response.body).css('nav .wide-only:first-child a') }
    let(:current) { sections.filter_map { |link| [link.text, link['aria-current']] if link['aria-current'] } }

    before { switch_on }

    it 'links to the pages, not to the sections of the home page', :aggregate_failures do
      get root_path

      expect(sections.pluck('href')).to eq(%w[/events /topics /users /locations])
      expect(current).to be_empty
    end

    it 'marks the page' do
      get '/de/events'

      expect(current).to eq([%w[Treffen page]])
    end

    it 'marks the section of a single event' do
      get event_path(create(:event))

      expect(current).to eq([%w[Treffen true]])
    end
  end

  describe 'the red bar' do
    let!(:event) { create(:event, name: 'Winter Ruby', date: 2.days.from_now, limit: 20, location: create(:location, name: 'Betahaus', street: 'Eifflerstr.')) }

    before { switch_on }

    def bar = Nokogiri::HTML(response.body).at_css('.bar')

    it 'names the event and says who is coming', :aggregate_failures do
      create_list(:participant, 6, event:)
      get root_path

      expect(bar.at_css('h2 a')).to have_attributes(text: 'Winter Ruby')
      expect(bar.at_css('h2 a')[:href]).to eq(event_path(event))
      expect(bar.css('.avatar').size).to eq(5)
      expect(bar.at_css('a[href="#attendees-heading"]').text).to eq('6 von 20 Plätzen')
      expect(response.body).to include('id="attendees-heading"')
      expect(bar.text).to include('Betahaus')
      expect(bar.text).not_to include('Eifflerstr.')
    end

    it 'invites people if nobody is coming yet', :aggregate_failures do
      get root_path

      expect(bar.text).to include(I18n.t('design_2026.be_the_first'))
      expect(bar.css('.avatar')).to be_empty
    end

    it 'has no name on the page of the event and no seats when it is over', :aggregate_failures do
      create(:participant, event:)
      get event_path(event)
      expect(bar.text).not_to include('Winter Ruby')
      expect(bar.css('.avatar').size).to eq(1)

      event.update!(date: 2.days.ago)
      get event_path(event)
      expect(bar.at_css('.bar__people')).to be_nil
    end
  end

  describe 'signed out' do
    before do
      Whitelabel.label = Whitelabel.label_for('hamburg')
      switch_on
    end

    it 'reaches every page', :aggregate_failures do
      event = create(:event_with_participants, date: 2.days.from_now, location: create(:location), attendee_information: 'Ring the bell')
      create(:event_with_participants, date: 2.months.ago, location: event.location)
      create(:material, event:, topic: create(:topic, event:))
      create(:topic, event: nil)

      seen = []
      queue = [root_path]
      while (path = queue.shift)
        get path
        follow_redirect! while response.redirect?
        expect(response).to be_ok, path
        expect(response.body).to include(marker), path
        expect(response.body).not_to include('Ring the bell'), path
        seen << path
        links = Nokogiri::HTML(response.body).css('a').pluck('href').map { |href| href.sub(/#.*/, '') }
        queue |= links.select { |href| href.start_with?('/') && href.exclude?('locale=') && href !~ /\.\w+\z/ } - seen
      end

      expect(seen).to include(event_path(event), events_path, topics_path, locations_path, none_locations_path, user_path(event.user))
      expect(seen.grep(/login|auth/)).not_to be_empty
    end

    it 'caches the home page', :aggregate_failures do
      ActionController::Base.perform_caching = true
      ActionController::Base.cache_store = ActiveSupport::Cache::MemoryStore.new
      create(:event, name: 'First', date: 2.days.from_now, description: 'First text')
      expect(get_home).to include('First text')

      Event.last.update!(description: 'Second text')
      expect(get_home).to include('First text')

      sign_in_via_github
      expect(get_home).to include('Second text')
    ensure
      ActionController::Base.perform_caching = false
      ActionController::Base.cache_store = Rails.cache
    end
  end

  describe 'every community in every language' do
    it 'renders without missing translations', :aggregate_failures do
      sign_in_via_github(admin: true, super_admin: true)

      Whitelabel.labels.select(&:enabled?).each do |label|
        switch_on(label)
        host! URI.parse(label.canonical_url).host
        # Sessions belong to a host
        sign_in_via_github

        I18n.available_locales.each do |locale|
          get root_url(locale:)

          expect(response).to be_ok, "#{label} #{locale}"
          expect(response.body).to include(marker), "#{label} #{locale}"
          expect(response.body).not_to match(/translation[_ ]missing/i), "#{label} #{locale}"
        end
      end
    end
  end
end
