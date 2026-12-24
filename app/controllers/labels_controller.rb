# frozen_string_literal: true

class LabelsController < ActionController::Base
  include LocaleDetection
  include Design2026

  protect_from_forgery with: :exception
  before_action :setup

  def index
    if Design2026.valid_preview_token?(params[:design])
      session[:design2026] = true
      return redirect_to(labels_path)
    end

    render layout: 'labels'
  end

  private

  def setup
    Whitelabel.reset!
    switch_locale
  end

  # Nobody can sign in on the main domain. Super admins get here with a token from a community page.
  def design_2026?
    session[:design2026].present?
  end
end
