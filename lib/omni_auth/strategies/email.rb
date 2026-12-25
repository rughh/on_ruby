# frozen_string_literal: true

# Based on https://github.com/weg-li/weg-li/blob/master/app/lib/omni_auth/strategies/email.rb
# Original author: https://github.com/phoet

require 'base64'

module OmniAuth
  module Strategies
    class Email
      include OmniAuth::Strategy

      def request_phase
        # Stay in the language of the page the sign-in started on, like /en/events
        locale = request.params['origin'].to_s[%r{\A/(?:#{I18n.available_locales.join('|')})(?=/|\z)}]
        attend = request.params.slice('attend').presence
        redirect ["#{locale}/sessions/email", attend&.to_query].compact.join('?')
      end

      def callback_phase
        token = request.params['token']
        fail!(:authenticity_error) if token.blank?

        # Not catching the exception until this is more tested
        # This way we'll get it reported in AppSignal for diagnosing
        decoded_token = EmailAuthToken.decode(token)

        @email = decoded_token['iss'].to_s.downcase
        @extra = decoded_token.slice('user_id', 'attend')
        fail!(:authenticity_error) if @email.blank?

        super
      end

      uid { Digest::SHA256.new.hexdigest(@email) }

      info { { 'email' => @email } }

      extra { @extra }
    end
  end
end
