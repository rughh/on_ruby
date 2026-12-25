# frozen_string_literal: true

module SuperAdmin
  class MaterialsController < Admin::MaterialsController
    include AllCommunities
  end
end
