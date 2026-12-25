# frozen_string_literal: true

# Based on https://github.com/weg-li/weg-li/blob/master/app/lib/token.rb
# Original author: https://github.com/phoet

class EmailAuthToken
  # user_id: the person who asked for the link while signed in, to add the address to the profile
  # attend: the event to sign up for afterwards
  def self.generate(
    email,
    user_id: nil,
    attend: nil,
    expiration: 15.minutes,
    secret: Rails.application.secret_key_base
  )
    now_seconds = Time.now.to_i
    payload = { iss: email, iat: now_seconds, exp: now_seconds + expiration, user_id:, attend: }.compact
    token = ::JWT.encode(payload, secret, 'HS256')
    Base64.encode64(token)
  end

  def self.decode(string, secret: Rails.application.secret_key_base)
    token = Base64.decode64(string)
    JWT.decode(token, secret, true, algorithm: 'HS256').first
  end
end
