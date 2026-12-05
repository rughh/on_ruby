# frozen_string_literal: true

# Talks to Discord's REST API. Credentials live in `Rails.application.credentials.discord`:
# client_id, client_secret, bot_token and redirect_uri (the callback on the main domain).
class DiscordApi
  BASE_URL = 'https://discord.com/api/v10'
  PERMISSIONS = (1 << 44) | (1 << 33) # CREATE_EVENTS | MANAGE_EVENTS

  Error = Class.new(StandardError)
  NotFound = Class.new(Error)

  class << self
    def config = Rails.application.credentials.discord
    def configured? = config.present?

    def authorize_url(state)
      query = {
        client_id: config[:client_id], scope: 'bot', permissions: PERMISSIONS,
        response_type: 'code', redirect_uri: config[:redirect_uri], state:,
      }.to_query
      "https://discord.com/oauth2/authorize?#{query}"
    end

    # Returns the guild ({ "id" => ..., "name" => ... }) the bot was just added to.
    def exchange_code(code)
      response = Faraday.post("#{BASE_URL}/oauth2/token", {
                                grant_type: 'authorization_code', code:, redirect_uri: config[:redirect_uri],
                                client_id: config[:client_id], client_secret: config[:client_secret],
                              })
      JSON.parse(handle(response)).fetch('guild')
    end

    def create_event(guild_id, payload) = handle(bot.post("guilds/#{guild_id}/scheduled-events", payload))
    def update_event(guild_id, id, payload) = handle(bot.patch("guilds/#{guild_id}/scheduled-events/#{id}", payload))
    def delete_event(guild_id, id) = handle(bot.delete("guilds/#{guild_id}/scheduled-events/#{id}"))

    private def bot
      Faraday.new("#{BASE_URL}/", headers: { 'Authorization' => "Bot #{config[:bot_token]}" }) do |f|
        f.request :json
        f.response :json
      end
    end

    private def handle(response)
      raise NotFound, response.body.to_s if response.status == 404
      raise Error, "Discord responded #{response.status}: #{response.body}" unless response.success?

      response.body
    end
  end
end
