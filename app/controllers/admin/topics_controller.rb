# frozen_string_literal: true

module Admin
  class TopicsController < ApplicationController
    before_action(only: %i[edit update destroy]) { @topic = find_record(Topic) }

    def index
      @topics = list(search(records(Topic), :name).ordered.includes(:user, :event))
    end

    def new
      @topic = Topic.new
      render :form
    end

    def edit
      render :form
    end

    def create
      @topic = Topic.new(topic_params)
      save @topic
    end

    def update
      @topic.assign_attributes(topic_params)
      save @topic
    end

    def destroy
      remove @topic
    end

    private def topic_params
      with_user_id(params.expect(topic: %i[name description proposal_type user_id event_id]))
    end
  end
end
