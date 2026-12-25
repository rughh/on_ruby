# frozen_string_literal: true

module SuperAdmin
  class JobsController < Admin::JobsController
    include AllCommunities
  end
end
