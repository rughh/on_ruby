# frozen_string_literal: true

# Include this in a controller once its templates exist in app/views_2026.
# Templates that are missing there fall back to app/views.
module Design2026
  extend ActiveSupport::Concern

  # Lets super admins see the new design on the main domain, where nobody can sign in
  def self.preview_token
    Rails.application.message_verifier(:design2026).generate(true, expires_in: 1.day)
  end

  def self.valid_preview_token?(token)
    Rails.application.message_verifier(:design2026).verified(token.to_s) == true
  end

  included do
    before_action :use_new_design, if: :design_2026?
  end

  # The redesign is only visible to super admins until it is finished. They are
  # always signed in, so it never ends up in the cache for anonymous visitors.
  protected def design_2026?
    signed_in? && current_user.super_admin?
  end

  protected def use_new_design
    prepend_view_path Rails.root.join('app/views_2026')
  end
end
