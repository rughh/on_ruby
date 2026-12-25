# frozen_string_literal: true

module SuperAdmin
  class TopicsController < Admin::TopicsController
    include AllCommunities
  end
end
