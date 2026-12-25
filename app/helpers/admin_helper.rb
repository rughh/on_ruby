# frozen_string_literal: true

module AdminHelper
  ADMIN_SECTIONS = {
    admin: %i[events topics locations materials highlights jobs discord_guilds users],
    super_admin: %i[events topics locations materials highlights jobs users participants likes authorizations],
  }.freeze

  ADMIN_LABELS = {
    virtual: 'Online', uid: 'UID', url: 'URL', zip: 'Zip code', long: 'Longitude', lat: 'Latitude',
    github: 'GitHub', github_issue: 'GitHub issue', linkedin: 'LinkedIn', remote_url: 'Link to the online meeting',
    proposal_type: 'Kind', start_at: 'From', end_at: 'Until', limit: 'Seats', created_at: 'Added', hide_jobs: 'Hides jobs',
    wheelmap_id: 'Wheelmap ID',
  }.freeze

  def admin_sections = ADMIN_SECTIONS.fetch(area)

  def admin_section_name(section) = section.to_s == 'discord_guilds' ? 'Discord' : section.to_s.humanize

  # For fields and columns
  def admin_label(name) = ADMIN_LABELS.fetch(name) { name.to_s.humanize }

  def admin_area_name = all_communities? ? 'Super-Admin' : title

  def community_name(label_id)
    t("label.#{label_id}.city", default: label_id.to_s)
  end

  def community_options
    Whitelabel.labels.map { |label| [community_name(label.label_id), label.label_id] }.sort
  end

  def community_filter?(model) = all_communities? && model.present? && model.column_names.include?('label')

  # The lists for super admins show which community a record belongs to
  def community_column = all_communities? ? [:community] : []

  def community_cell(record)
    tag.td(community_name(record&.label)) if all_communities?
  end

  # In the time zone of its community, super admins see several of them in one list
  def event_time(event)
    zone = Whitelabel.label_for(event.label)&.default_time_zone || Time.zone

    l(event.date.in_time_zone(zone), format: '%-d %B %Y, %H:%M')
  end

  # Stays on one line in the lists
  def admin_count(number, word) = pluralize(number, word).tr(' ', "\u00a0")

  # Pages of other communities are on another host
  def public_record_url(record)
    path = polymorphic_path(record)

    all_communities? && !record.is_a?(User) ? URI.join(label_url(Whitelabel.label), path).to_s : path
  end

  def field_error(form, name)
    form.object.errors.messages_for(name.to_s.delete_suffix('_id').to_sym).first
  end

  # Admin::ApplicationController#with_user_id reads the id from it
  def person_option(user)
    return unless user

    "#{user.missing_name? ? user.nickname.truncate(12) : user.name} (#{user.id})"
  end

  def event_options
    Event.ordered.map { |event| ["#{event.name} (#{l(event.date, format: :design_2026_date)})", event.id] }
  end
end
