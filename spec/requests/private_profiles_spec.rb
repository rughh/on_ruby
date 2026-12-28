require 'spec_helper'

describe 'Private profiles', type: :request do
  let(:event) { create(:event, date: 2.days.from_now) }
  let(:ada) { create(:user, name: 'Ada Private', public_profile: false) }
  let(:grace) { create(:user, name: 'Grace Public') }

  before { [ada, grace].each { |user| create(:participant, event:, user:) } }

  it 'makes new profiles public' do
    sign_in_via_github

    expect(User.last).to be_public_profile
  end

  it 'can be changed by their owner' do
    login_as(grace)
    patch user_path(grace), params: { user: { public_profile: '0' } }

    expect(grace.reload).not_to be_public_profile
  end

  it 'keeps them out of the lists and the sitemap', :aggregate_failures do
    [root_path, users_path, sitemap_path(id: 'hamburg', format: :xml)].each do |path|
      get path

      expect(response.body).to include(user_path(grace)), path
      expect(response.body).not_to include(user_path(ada)), path
    end
  end

  it 'does not tell anybody else that they exist', :aggregate_failures do
    missing = "/users/ada-#{User.maximum(:id) + 1}"
    [nil, grace].each do |user|
      login_as(user) if user
      statuses = [user_path(ada), missing].map { |path| get(path) }

      expect(statuses).to eq([404, 404])
    end
  end

  it 'gives search engines the name of a speaker, but no address' do
    create(:topic, event:, user: ada)
    get event_path(event, format: :jsonld)

    expect(JSON.parse(response.body)['performer']).to eq([{ '@type' => 'Person', 'name' => 'Ada Private' }])
  end

  it 'tells them that they are not in the list when they sign up', :aggregate_failures do
    { false => 'flash.now_participating_privately', true => 'flash.now_participating' }.each do |public_profile, message|
      login_as(create(:user, public_profile:))
      post event_participants_path(event)

      expect(flash[:notice]).to eq(I18n.t(message))
    end
  end

  it 'leaves them out of the JSON', :aggregate_failures do
    get event_path(event, format: :json)

    expect(JSON.parse(response.body)['participants'].pluck('user_id')).to eq([grace.id])
  end

  { 'the old design' => false, 'the 2026 design' => true }.each do |design, switched_on|
    context "with #{design}" do
      before { allow(Whitelabel.labels.first).to receive(:design_2026?).and_return(switched_on) }

      it 'shows them only to the organizers', :aggregate_failures do
        get event_path(event)
        expect(response.body).to include('Grace Public')
        expect(response.body).not_to include('Ada Private')

        login_as(grace)
        get event_path(event)
        expect(response.body).not_to include('Ada Private')

        login_as(ada)
        get event_path(event)
        # The greeting and the menu contain the name as well, but not as a link
        links = Nokogiri::HTML(response.body).css('a').map { |link| link.text.strip }
        expect(links).to include('Grace Public')
        expect(links).not_to include('Ada Private')

        [event.user, create(:admin_user), create(:user, super_admin: true)].each do |user|
          login_as(user)
          get event_path(event)
          expect(response.body).to include('Ada Private')
        end
      end

      it 'leaves them out of the likes of a topic', :aggregate_failures do
        topic = create(:topic)
        [ada, grace].each { |user| create(:like, topic:, user:) }
        get topic_path(topic)

        expect(response.body).to include('Grace Public', 'Eine Person mit privatem Profil wird hier nicht angezeigt')
        expect(response.body).not_to include('Ada Private')
      end

      it 'says how many aren\'t listed when nobody else is', :aggregate_failures do
        topic = create(:topic)
        event.participants.where(user: grace).destroy_all
        create(:like, topic:, user: ada)

        [topic_path(topic), event_path(event)].each do |path|
          get path
          expect(response.body).to include('Eine Person mit privatem Profil wird hier nicht angezeigt'), path
        end
      end

      it 'shows them to themselves and the organizers', :aggregate_failures do
        [ada, create(:admin_user), create(:user, super_admin: true)].each do |user|
          login_as(user)
          get user_path(ada)
          expect(response.body).to include('Ada Private', event_path(event))
        end
      end

      it 'names them for what they contribute, but without a link', :aggregate_failures do
        topic = create(:topic, event:, user: ada)
        create(:material, event:, user: ada)
        event.update!(user: ada)
        allow(Whitelabel.labels.first).to receive(:organizers).and_return([ada.nickname])

        [event_path(event), topic_path(topic), root_path, topics_path, events_path, none_locations_path].each do |path|
          get path
          expect(response).to be_ok
          expect(response.body).not_to include(user_path(ada)), path
        end
        get event_path(event)
        expect(response.body).to include('Ada Private')
      end
    end
  end

  it 'still counts them in the 2026 design' do
    allow(Whitelabel.labels.first).to receive(:design_2026?).and_return(true)
    get event_path(event, locale: :en)

    expect(response.body).to include('2 people are coming', 'One person with a private profile')
  end
end
