# frozen_string_literal: true

# Mirrors an upcoming event as a scheduled event on every Discord server of its usergroup.
class DiscordEventSyncJob < ApplicationJob
  def perform(label, event_id)
    Whitelabel.with_label(Whitelabel.label_for(label)) do
      event = Event.find_by(id: event_id)

      DiscordGuild.where(label:).find_each do |guild|
        sync(guild.discord_scheduled_events.find_or_initialize_by(event_id:), event)
      rescue DiscordApi::Error => e
        Rails.error.report(e) # one broken server must not keep the others from syncing
      end
    end
  end

  private def sync(copy, event)
    if event.nil?
      remove(copy)
    elsif event.date.future?
      create_or_update(copy, event)
    end
  end

  private def create_or_update(copy, event)
    if copy.persisted?
      begin
        return DiscordApi.update_event(copy.discord_guild.guild_id, copy.discord_event_id, payload(event))
      rescue DiscordApi::NotFound
        nil # deleted by hand in Discord: create it again
      end
    end

    created = DiscordApi.create_event(copy.discord_guild.guild_id, payload(event))
    copy.update!(discord_event_id: created['id'])
  end

  private def remove(copy)
    return if copy.new_record?

    begin
      DiscordApi.delete_event(copy.discord_guild.guild_id, copy.discord_event_id)
    rescue DiscordApi::NotFound
      nil # already gone
    end
    copy.destroy!
  end

  private def payload(event)
    url = Rails.application.routes.url_helpers.event_url(id: event, host: Whitelabel[:canonical_url])
    {
      name: event.name.truncate(100),
      description: "#{url}\n\n#{event.description}".truncate(1000),
      scheduled_start_time: event.date.iso8601,
      scheduled_end_time: event.end_date.iso8601,
      privacy_level: 2,  # GUILD_ONLY
      entity_type: 3,    # EXTERNAL
      entity_metadata: { location: location(event, url).truncate(100) },
    }
  end

  private def location(event, url)
    location = event.location
    return event.remote_url.presence || url if location.nil? || location.virtual

    [location.name, "#{location.street} #{location.house_number}".strip, location.city].compact_blank.join(', ')
  end
end
