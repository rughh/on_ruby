require 'spec_helper'

RSpec.describe 'Event registration', type: :system do
  let!(:event) do
    create(
      :event,
      name: 'Ruby System Spec Event',
      date: 1.day.from_now,
      description: 'An event for the RSVP system spec.'
    )
  end

  before do
    driven_by_rack_test
    Capybara.app_host = 'http://hamburg.onruby.de'
    OmniAuth.config.test_mode = true
    OmniAuth.config.mock_auth[:github] = OmniAuth::AuthHash.new(GITHUB_AUTH_HASH)
  end

  after do
    OmniAuth.config.mock_auth.clear
    OmniAuth.config.test_mode = false
  end

  it 'allows an authenticated user to RSVP to an upcoming event' do
    visit login_path
    within('#nav') { click_button I18n.t('login.github_login') }
    expect(page).to have_link(I18n.t('login.profile'))

    visit event_path(event)
    expect(page).to have_button(I18n.t('show.attend'))

    click_button I18n.t('show.attend')

    expect(page).to have_current_path(event_path(event))
    expect(page).to have_content(I18n.t('flash.now_participating'))
    expect(page).to have_button(I18n.t('show.not_attend'))
    expect(event.reload.participants.where(user: User.find_by!(email: GITHUB_AUTH_HASH['info']['email'])).count).to eq(1)

    click_button I18n.t('show.not_attend')

    expect(page).to have_current_path(event_path(event))
    expect(event.reload.participants.count).to eq(0)
  end

  describe 'attending while signed out' do
    let(:user) { User.last }

    def attend_through_github
      visit event_path(event)
      click_link I18n.t('show.attend'), match: :first
      expect(page).to have_content(event.name)
      within('#content, .list-group') { click_button text: /GitHub/ }
    end

    [false, true].each do |design|
      it "signs up right after signing in, #{design ? 'new' : 'old'} design", :aggregate_failures do
        allow(Whitelabel.label_for('hamburg')).to receive(:design_2026?).and_return(design)

        attend_through_github

        expect(page).to have_current_path(event_path(event))
        expect(page).to have_content(I18n.t('flash.now_participating'))
        expect(event.users).to eq([user])
      end
    end

    it 'keeps the language of the page', :aggregate_failures do
      visit "/en#{event_path(event)}"
      click_link 'Attend', match: :first
      click_button 'GitHub Login', match: :first

      expect(page).to have_current_path("/en#{event_path(event)}")
    end

    it 'says so if somebody was faster', :aggregate_failures do
      event.update!(limit: 1)
      visit event_path(event)
      create(:participant, event:)

      attend_through_github

      expect(page).to have_content(I18n.t('flash.already_closed'))
      expect(event.participants.count).to eq(1)
    end

    it 'does not sign up through the menu or for an event that is over', :aggregate_failures do
      visit event_path(event)
      within('#nav') { click_button I18n.t('login.github_login') }
      expect(event.participants).to be_empty

      event.update!(date: 1.day.ago)
      page.driver.reset!
      visit login_path(attend: event)
      expect(page).to have_no_content(event.name)
      click_button text: /GitHub/, match: :first
      expect(event.participants).to be_empty
    end
  end

  describe 'attending with a link from an email' do
    include ActiveJob::TestHelper

    it 'works in another browser', :aggregate_failures do
      OmniAuth.config.test_mode = false
      visit event_path(event)
      click_link I18n.t('show.attend'), match: :first
      within('.list-group') { click_button text: /mail/i }
      fill_in 'email', with: 'new@example.org'
      perform_enqueued_jobs { click_button I18n.t('email_auth.submit') }

      page.driver.reset!
      visit URI.parse(ActionMailer::Base.deliveries.last.body.decoded[%r{https?://\S+}]).request_uri

      expect(User.last.email).to eq('new@example.org')
      expect(event.users).to eq([User.last])
      # New people have to add their name first
      expect(page).to have_current_path(edit_user_path(User.last))
      expect(page).to have_content(I18n.t('flash.now_participating'))
    end
  end

  it 'takes people who are signed in to the event', :aggregate_failures do
    visit login_path
    click_button I18n.t('login.github_login'), match: :first
    visit login_path(attend: event)

    expect(page).to have_current_path(event_path(event))
    expect(event.participants).to be_empty
  end
end
