# frozen_string_literal: true

module SuperAdmin
  class LikesController < Admin::ApplicationController
    include AllCommunities

    def index
      records = search(records(Like).joins(:user), User.arel_table[:name], User.arel_table[:nickname])
      @likes = list(records.order(created_at: :desc).includes(:user, :topic))
    end

    def destroy
      remove find_record(Like)
    end
  end
end
