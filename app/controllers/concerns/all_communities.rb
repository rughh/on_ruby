# frozen_string_literal: true

# Turns a controller of the community admin into one for super admins, who see the records of all
# communities. The default scopes only know one community, so this switches to the one a record
# belongs to as soon as it is known.
module AllCommunities
  extend ActiveSupport::Concern

  SCOPED_MODELS = [Event, Location, Topic].freeze

  included do
    before_action :switch_to_requested_community
  end

  private def process_action(...)
    label = Whitelabel.label
    super
  ensure
    Whitelabel.label = label
  end

  private def authenticate_area! = authenticate_super_admin_user!

  private def area = :super_admin

  private def all_communities? = true

  private def records(model)
    records = model.unscoped
    return records unless params[:community].present? && model.column_names.include?('label')

    records.where(label: params[:community])
  end

  private def find_record(model)
    record = model.unscoped.then { |records| model.respond_to?(:from_param) ? records.from_param(params[:id]) : records.find(params[:id]) }
    switch_community(record.is_a?(Material) ? Event.unscoped.find_by(id: record.event_id)&.label : record.try(:label))
    record
  end

  # Also loads the associations without the default scopes
  private def list(records)
    page = super
    SCOPED_MODELS.reduce(-> { page.load }) { |load, model| -> { model.unscoped(&load) } }.call
  end

  private def switch_to_requested_community = switch_community(params[:community])

  private def switch_community(label_id)
    label = Whitelabel.labels.find { |candidate| candidate.label_id == label_id }
    return unless label

    Whitelabel.label = label
    switch_time_zone
  end
end
