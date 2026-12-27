# frozen_string_literal: true

# Discord redirects here after an admin added the bot to a server. Lives on a single host
# (Discord only accepts registered redirect URIs), so the label comes from the signed state.
class DiscordController < ApplicationController
  def callback
    state = Rails.application.message_verifier(:discord).verified(params[:state].to_s)
    return head(:bad_request) unless state
    return head(:forbidden) unless Whitelabel.with_label(Whitelabel.find_label(state['label'])) { User.find_by(id: state['user_id'])&.admin? }

    if params[:code].present?
      guild = DiscordApi.exchange_code(params[:code])
      DiscordGuild.find_or_initialize_by(label: state['label'], guild_id: guild['id']).update!(name: guild['name'])
    end

    # Built from whitelabel.yml, never from the request: its host header is attacker-controlled.
    redirect_to "#{Whitelabel.label_for(state['label']).canonical_url}#{admin_discord_guilds_path}", allow_other_host: true
  end
end
