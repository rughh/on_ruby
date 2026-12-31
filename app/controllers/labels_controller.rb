# frozen_string_literal: true

class LabelsController < ActionController::Base
  include LocaleDetection
  include Design2026

  layout 'labels'

  protect_from_forgery with: :exception
  before_action :setup

  expose(:labels) { Whitelabel.labels.select(&:enabled?) }

  def index
    respond_to do |format|
      format.html
      format.json { render json: labels.as_json(only: %w[label_id canonical_url]) }
    end
  end

  private

  def setup
    Whitelabel.reset!
    switch_locale
  end

  # The overview belongs to all communities, it follows the first one that switches
  def design_2026?
    Whitelabel.labels.any?(&:design_2026?)
  end
end
