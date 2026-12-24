# frozen_string_literal: true

class LocationsController < ApplicationController
  include Design2026

  expose(:location, find: ->(id, scope) { scope.from_slug(id) })
  expose(:locations)  { Location.ordered }
  expose(:organizers) { User.organizers.with_counts }
  expose(:stats)      { Event.stats }

  def index; end

  def show; end

  def none; end
end
