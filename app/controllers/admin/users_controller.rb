# frozen_string_literal: true

module Admin
  class UsersController < ApplicationController
    before_action(only: %i[edit update destroy]) { @user = find_record(User) }

    def index
      @users = list(search(records(User), :name, :nickname).ordered.with_counts)
    end

    def edit
      render :form
    end

    def update
      @user.assign_attributes(user_params)
      save @user
    end

    def destroy
      remove @user
    end

    # Only people who signed up for a meetup of this community
    private def records(model) = model.peers

    private def user_params
      params.expect(user: %i[nickname name image location description email github linkedin url admin freelancer available hide_jobs])
    end
  end
end
