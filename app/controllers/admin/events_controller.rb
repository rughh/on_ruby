# frozen_string_literal: true

module Admin
  class EventsController < ApplicationController
    before_action(only: %i[show edit update destroy connect]) { @event = find_record(Event) }

    def index
      @events = list(search(records(Event), :name).order(date: :desc).includes(:location, :participants, :topics))
    end

    def new
      @event = Event.new(date: Whitelabel[:next_event_date], user: current_user)
      render :form
    end

    def show
      @proposals = Topic.undone.ordered.includes(:user)
    end

    def edit
      render :form
    end

    def create
      @event = Event.new(event_params)
      save @event, -> { [area, @event] }
    end

    def update
      @event.assign_attributes(event_params)
      save @event, -> { [area, @event] }
    end

    def destroy
      remove @event
    end

    # The next regular meetup, with the texts, the host and the location of the last one
    def duplicate
      event = I18n.with_locale(Whitelabel[:default_locale]) { Event.duplicate! }
      redirect_to [:edit, area, event], notice: 'The event was copied. Please check the date and the texts.'
    rescue ActiveRecord::RecordInvalid => e
      redirect_to index_path, alert: e.record.errors.full_messages.to_sentence
    end

    def connect
      topic = Topic.undone.find(params[:topic_id])
      topic.update!(event: @event)
      @event.particpate(topic.user)

      redirect_to [area, @event], notice: "\"#{topic.name}\" is now part of the event."
    end

    private def event_params
      with_user_id(params.expect(event: %i[date name description attendee_information remote_url user_id location_id limit github_issue]))
    end
  end
end
