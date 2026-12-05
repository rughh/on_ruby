# frozen_string_literal: true

require 'administrate/base_dashboard'

class DiscordGuildDashboard < Administrate::BaseDashboard
  ATTRIBUTE_TYPES = {
    name: Field::String,
    guild_id: Field::String,
    created_at: Field::DateTime,
  }.freeze

  COLLECTION_ATTRIBUTES = %i[name guild_id created_at].freeze
  SHOW_PAGE_ATTRIBUTES = [].freeze
  FORM_ATTRIBUTES = [].freeze

  # Admins know them as servers, Discord's API calls them guilds.
  def self.resource_name(opts) = opts[:count] == 1 ? 'Discord server' : 'Discord servers'

  def display_resource(resource)
    resource.name
  end
end
