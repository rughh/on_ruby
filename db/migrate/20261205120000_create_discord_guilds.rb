class CreateDiscordGuilds < ActiveRecord::Migration[8.1]
  def change
    create_table :discord_guilds do |t|
      t.string :label, null: false
      t.string :guild_id, null: false
      t.string :name
      t.timestamps
      t.index %i[label guild_id], unique: true
    end

    # One row per event and server, since every server assigns its own id.
    # No foreign key on event_id: the row has to outlive a destroyed event until its Discord copy is deleted.
    create_table :discord_scheduled_events do |t|
      t.references :discord_guild, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.integer :event_id, null: false
      t.string :discord_event_id, null: false
      t.timestamps
      t.index %i[discord_guild_id event_id], unique: true, name: 'index_discord_scheduled_events_on_guild_and_event'
    end
  end
end
