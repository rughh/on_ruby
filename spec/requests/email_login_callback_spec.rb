require 'spec_helper'

# The happy path lives in spec/system/email_authentication_spec.rb.
describe 'GET /auth/email/callback', type: :request do
  it 'does not sign in with an expired or forged token', :aggregate_failures do
    expired = EmailAuthToken.generate('someone@example.org', expiration: -1)
    forged = EmailAuthToken.generate('someone@example.org', secret: 'not the app secret')

    [expired, forged].each do |token|
      get '/auth/email/callback', params: { token: }

      expect(response.location).to include('/auth/failure')
    end
    expect(User.count).to eq(0)
  end

  context 'when somebody is signed in' do
    let(:user) { create(:user) }

    def open_link(**)
      get '/auth/email/callback', params: { token: EmailAuthToken.generate('other@example.org', **) }
      expect(response).to redirect_to(%r{/users/.*edit|/\z})
    end

    before do
      login_as(user)
      OmniAuth.config.test_mode = false
    end

    it 'adds the address to the profile of the person who asked for it' do
      open_link(user_id: user.id)

      expect(user.authorizations.pluck(:provider)).to contain_exactly('google_oauth2', 'email')
    end

    [nil, 0].each do |asked_by|
      it "does not add it if #{asked_by ? 'another person' : 'nobody signed in'} asked for it", :aggregate_failures do
        open_link(user_id: asked_by)

        expect(user.authorizations.pluck(:provider)).not_to include('email')
        expect(User.find(session[:user_id])).to have_attributes(email: 'other@example.org')
      end
    end

    it 'remembers who asked for the link' do
      expect(EmailAuthToken).to receive(:generate).with('other@example.org', user_id: user.id, attend: nil).and_call_original

      post '/sessions/email_login', params: { email: 'other@example.org' }
    end
  end
end
