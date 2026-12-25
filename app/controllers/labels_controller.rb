# frozen_string_literal: true

class LabelsController < ActionController::Base
  include LocaleDetection
  include Design2026

  protect_from_forgery with: :exception
  before_action :setup

  def index
    render layout: 'labels'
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
