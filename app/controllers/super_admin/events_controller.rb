# frozen_string_literal: true

module SuperAdmin
  class EventsController < Admin::EventsController
    include AllCommunities
  end
end
