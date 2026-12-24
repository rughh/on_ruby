# frozen_string_literal: true

# Include this in a controller once its templates exist in app/views_2026.
# Templates that are missing there fall back to app/views.
module Design2026
  extend ActiveSupport::Concern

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
