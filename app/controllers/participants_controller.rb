# frozen_string_literal: true

class ParticipantsController < ApplicationController
  include Attending

  before_action :authenticate!

  expose(:event) { Event.from_param(params[:event_id]) }

  def create
    redirect_to event_path(event), attend(event)
  end

  def destroy
    participant = Participant.find params[:id]
    if participant.owned_by? current_user
      participant.destroy
      redirect_to event_path(participant.event), notice: t('flash.dont_participate')
    else
      redirect_to event_path(participant.event), alert: t('flash.forbidden')
    end
  end
end
