# frozen_string_literal: true

# A Discord server a usergroup installed the bot into. A label can have several (its own, Ruby Europe, ...).
class DiscordGuild < ApplicationRecord
  has_many :discord_scheduled_events, dependent: :delete_all

  validates :label, :guild_id, presence: true
  validates :guild_id, uniqueness: { scope: :label }
end
