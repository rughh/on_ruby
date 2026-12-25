# frozen_string_literal: true

module SuperAdmin
  class HighlightsController < Admin::HighlightsController
    include AllCommunities
  end
end
