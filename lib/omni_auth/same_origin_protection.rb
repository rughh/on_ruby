# frozen_string_literal: true

module OmniAuth
  # Only our own pages may start a sign-in. Another website could otherwise connect its login to the
  # profile of somebody who is signed in.
  #
  # Browsers tell where a request comes from, and websites can't change that. So the buttons don't
  # need a token, which would need a session, and pages with a session can't be cached.
  class SameOriginProtection
    def self.call(env)
      request = ActionDispatch::Request.new(env)
      site = request.headers['Sec-Fetch-Site']
      return if site ? site == 'same-origin' : request.headers['Origin'] == request.base_url

      raise AuthenticityError, "sign-in from another site: #{site || request.headers['Origin'].inspect}"
    end
  end
end
