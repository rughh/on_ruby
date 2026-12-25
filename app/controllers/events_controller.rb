# frozen_string_literal: true

class EventsController < ApplicationController
  include Design2026
  include IcalHelper

  expose(:events) { Event.ordered.page(params[:page]) }
  expose(:event)  { Event.includes(materials: :user, topics: :user, participants: :user).from_param(params[:id]) }

  def index
    respond_to do |format|
      format.html
      format.xml  { render layout: false }
      format.json { render json: events.as_api_response(:ios_v1) }
      format.ics  { render plain: icalendar(*events, name: I18n.tw('title')) }
      format.jsonld { render json: helpers.json_ld_event_list(events) }
    end
  end

  def show
    respond_to do |format|
      format.html
      format.json do
        render json: event.as_api_response(:ios_v1)
      end
      format.ics do
        render plain: icalendar(event)
      end
      format.jsonld do
        render json: helpers.json_ld_event(event)
      end
    end
  end
end
