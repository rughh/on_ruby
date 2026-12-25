# frozen_string_literal: true

module SuperAdmin
  class LocationsController < Admin::LocationsController
    include AllCommunities
  end
end
