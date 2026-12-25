# frozen_string_literal: true

module SuperAdmin
  class ParticipantsController < Admin::ApplicationController
    include AllCommunities

    def index
      records = search(records(Participant).joins(:user), User.arel_table[:name], User.arel_table[:nickname])
      @participants = list(records.order(created_at: :desc).includes(:user, :event))
    end

    def destroy
      remove find_record(Participant)
    end
  end
end
