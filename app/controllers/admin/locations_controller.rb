# frozen_string_literal: true

module Admin
  class LocationsController < ApplicationController
    before_action(only: %i[edit update destroy]) { @location = find_record(Location) }

    def index
      @locations = list(search(records(Location), :name, :street, :city).ordered.includes(:events))
    end

    def new
      @location = Location.new
      render :form
    end

    def edit
      render :form
    end

    def create
      @location = Location.new(location_params)
      save @location
    end

    def update
      @location.assign_attributes(location_params)
      save @location
    end

    def destroy
      remove @location
    end

    private def location_params
      params.expect(location: %i[name url company virtual street house_number zip city wheelmap_id lat long])
    end
  end
end
