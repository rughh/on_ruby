# frozen_string_literal: true

module Attending
  # Signs up the current user, returns the message about it for redirect_to
  private def attend(event)
    if event.users.include?(current_user)
      { alert: t('flash.already_participating') }
    elsif event.closed?
      { alert: t('flash.already_closed') }
    else
      event.particpate(current_user)
      { notice: t('flash.now_participating') }
    end
  end
end
