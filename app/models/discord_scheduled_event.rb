# frozen_string_literal: true

# The copy of an event on one Discord server.
class DiscordScheduledEvent < ApplicationRecord
  belongs_to :discord_guild

  validates :event_id, :discord_event_id, presence: true
end
