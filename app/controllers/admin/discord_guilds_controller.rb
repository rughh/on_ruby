# frozen_string_literal: true

module Admin
  # The Discord servers a usergroup syncs its events to; see DiscordEventSyncJob.
  class DiscordGuildsController < Admin::ApplicationController
    # Sends the admin to Discord to add the bot to a server; see DiscordController#callback.
    def new
      state = Rails.application.message_verifier(:discord).generate(
        { 'label' => Whitelabel[:label_id], 'user_id' => current_user.id },
        expires_in: 1.hour
      )
      redirect_to DiscordApi.authorize_url(state), allow_other_host: true
    end

    private def scoped_resource
      DiscordGuild.where(label: Whitelabel[:label_id])
    end

    private def find_resource(param)
      scoped_resource.find(param)
    end

    # The index renders its own connect button; Administrate's would read "discord server erstellen".
    private def authorized_action?(_resource, action_name)
      action_name.to_s != 'new'
    end
  end
end
