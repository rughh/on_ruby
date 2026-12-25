# frozen_string_literal: true

module Admin
  # The Discord servers a usergroup syncs its events to; see DiscordEventSyncJob.
  class DiscordGuildsController < ApplicationController
    def index
      @discord_guilds = list(records(DiscordGuild).order(:name))
    end

    # Sends the admin to Discord to add the bot to a server; see DiscordController#callback.
    def new
      state = Rails.application.message_verifier(:discord).generate(
        { 'label' => Whitelabel[:label_id], 'user_id' => current_user.id },
        expires_in: 1.hour
      )
      redirect_to DiscordApi.authorize_url(state), allow_other_host: true
    end

    def destroy
      remove find_record(DiscordGuild)
    end

    private def records(model) = model.where(label: Whitelabel[:label_id])
  end
end
