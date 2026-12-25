# frozen_string_literal: true

# Include this in a controller once its templates exist in app/views_2026.
# Templates that are missing there fall back to app/views.
module Design2026
  extend ActiveSupport::Concern

  included do
    before_action :use_new_design, if: :design_2026?
  end

  # Every community switches on its own, with "design_2026: true" in whitelabel.yml
  protected def design_2026?
    Whitelabel.label.design_2026?
  end

  protected def use_new_design
    prepend_view_path Rails.root.join('app/views_2026')
  end
end
