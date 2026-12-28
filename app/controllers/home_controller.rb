# frozen_string_literal: true

class HomeController < ApplicationController
  include Design2026

  expose(:current_event)    { Event.current.first }
  expose(:events)           { Event.latest.limit(10) }
  expose(:people)           { User.public_profiles.peers.shuffled.with_counts.limit(3 * 5) }
  expose(:undone_topics)    { Topic.ordered.undone }
  expose(:upcoming_topics)  { Topic.ordered.upcoming }
  expose(:done_topics)      { Topic.ordered.done.limit(10) }
  expose(:organizers)       { User.organizers.with_counts }
  expose(:locations)        { Location.recent }

  def index; end
end
