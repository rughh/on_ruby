# frozen_string_literal: true

class ApiController < ApplicationController
  before_action :api_sign_in

  expose(:topics)     { Topic.all }
  expose(:locations)  { Location.all }
  expose(:events)     { Event.ordered }
  expose(:users)      { User.public_profiles.ordered }

  def index
    hash = {
      topics: topics.as_api_response(:ios_v1),
      locations: locations.as_api_response(:ios_v1),
      events: events.as_api_response(:ios_v1),
      users: users.as_api_response(:ios_v1),
    }

    render json: hash
  end

  private

  def api_sign_in
    key = request.headers['x-api-key'] || params['x-api-key']
    head :unauthorized if key != ENV['HOR_API_KEY']
  end
end
