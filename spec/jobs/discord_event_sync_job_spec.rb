require 'spec_helper'

describe DiscordEventSyncJob do
  let(:events_url) { 'https://discord.com/api/v10/guilds/42/scheduled-events' }
  let(:event) { create(:event, date: 2.days.from_now) }
  let!(:guild) { DiscordGuild.create!(label: event.label, guild_id: '42', name: 'Hamburg') }

  before { allow(DiscordApi).to receive(:config).and_return({ bot_token: 'token' }) }

  # Jobs run outside a request, so no label is set.
  def run
    label = event.label
    Whitelabel.reset!
    described_class.perform_now(label, event.id)
  end

  def copy_on(guild, id) = guild.discord_scheduled_events.create!(event_id: event.id, discord_event_id: id)
  def json(body) = { status: 200, body: body.to_json, headers: { 'Content-Type' => 'application/json' } }

  it 'creates the Discord event and remembers its id' do
    request = stub_request(:post, events_url)
              .with(headers: { 'Authorization' => 'Bot token' }, body: hash_including('name' => event.name, 'entity_type' => 3))
              .to_return(json(id: '7'))

    run

    expect(request).to have_been_requested
    expect(guild.discord_scheduled_events.pluck(:event_id, :discord_event_id)).to eq([[event.id, '7']])
  end

  it 'syncs to every server of the label, each with its own id' do
    europe = DiscordGuild.create!(label: event.label, guild_id: '99', name: 'Ruby Europe')
    DiscordGuild.create!(label: 'berlin', guild_id: '13', name: 'Berlin') # WebMock fails on a request to it
    stub_request(:post, events_url).to_return(json(id: '7'))
    stub_request(:post, 'https://discord.com/api/v10/guilds/99/scheduled-events').to_return(json(id: '8'))

    run

    expect(europe.discord_scheduled_events.sole.discord_event_id).to eq('8')
    expect(guild.discord_scheduled_events.sole.discord_event_id).to eq('7')
  end

  it 'keeps syncing the other servers when one fails' do
    DiscordGuild.create!(label: event.label, guild_id: '99', name: 'Ruby Europe')
    stub_request(:post, 'https://discord.com/api/v10/guilds/99/scheduled-events').to_return(status: 403, body: '{}')
    stub_request(:post, events_url).to_return(json(id: '7'))
    expect(Rails.error).to receive(:report).with(an_instance_of(DiscordApi::Error))

    run

    expect(guild.discord_scheduled_events.sole.discord_event_id).to eq('7')
  end

  it 'updates an existing Discord event' do
    copy_on(guild, '7')
    request = stub_request(:patch, "#{events_url}/7").to_return(status: 200, body: '{}')

    run

    expect(request).to have_been_requested
  end

  it 'recreates the Discord event when it was deleted in Discord' do
    copy_on(guild, '7')
    stub_request(:patch, "#{events_url}/7").to_return(status: 404, body: '{}')
    stub_request(:post, events_url).to_return(json(id: '8'))

    run

    expect(guild.discord_scheduled_events.sole.discord_event_id).to eq('8')
  end

  it 'deletes the Discord event when the event was destroyed' do
    copy_on(guild, '7')
    request = stub_request(:delete, "#{events_url}/7").to_return(status: 204)
    event.destroy

    run

    expect(request).to have_been_requested
    expect(DiscordScheduledEvent.count).to eq(0)
  end

  it 'leaves past events alone' do
    event.update!(date: 2.days.ago)

    expect { run }.not_to raise_error # WebMock would raise on any request
  end

  it 'does nothing without a connected Discord server' do
    guild.destroy

    expect { run }.not_to raise_error
  end
end
