# frozen_string_literal: true

module SuperAdmin
  class AuthorizationsController < Admin::ApplicationController
    include AllCommunities

    def index
      records = search(records(Authorization).left_joins(:user), :uid, User.arel_table[:name], User.arel_table[:nickname])
      @authorizations = list(records.order(created_at: :desc).includes(:user))
    end

    def destroy
      remove find_record(Authorization)
    end
  end
end
