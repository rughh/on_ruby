# frozen_string_literal: true

module SuperAdmin
  class UsersController < Admin::UsersController
    include AllCommunities

    private def records(model) = model.unscoped
  end
end
