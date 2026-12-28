# frozen_string_literal: true

module EventsHelper
  def participation_link(event, link_class: 'btn btn-primary')
    if signed_in?
      if current_user.participates?(event)
        button_to t('show.not_attend'), [event, current_user.participation(event)], method: :delete, class: link_class
      elsif event.closed?
        link_to t('show.attend'), '#', data: { disable: t('flash.already_closed') }, class: link_class
      else
        button_to t('show.attend'), [event, Participant.new], method: :post, class: link_class
      end
    else
      link_to t('show.attend'), login_path(origin: event_path(event), attend: event), class: link_class
    end
  end

  def all_events_webcal_link
    fa_icon('calendar', text: link_to(t('events.webcal'), events_url(format: :ics, protocol: 'webcal')))
  end

  def all_events_rss_link
    fa_icon('rss', text: link_to(t('events.rss'), events_url(format: :xml)))
  end

  def events_im_attending_link
    fa_icon('calendar', text: link_to(t('events.webcal'), calendar_user_url(id: current_user, format: :ics, protocol: 'webcal')))
  end

  def login_to_attend(event)
    t('show.login_to_attend', event: event.name, date: l(event.date.to_date, format: :long))
  end

  # Might be a door code: only for people who are coming and those who organize the event
  def attendee_information_visible?(event)
    signed_in? && (current_user.participates?(event) || organizes?(event))
  end

  # Only organizers see the attendees with a private profile. Not even they themselves do, so that
  # the list is the same for everybody else.
  def visible_attendees(event)
    organizes?(event) ? event.users : event.users.public_profiles
  end

  private def organizes?(event)
    signed_in? && (current_user == event.user || current_user.admin? || current_user.super_admin?)
  end

  def remote_url_link(event, link_class: 'btn btn-primary')
    return unless signed_in? && current_user.participates?(event) && event.remote_url.present?

    link_to t('events.connect_remotely'), event.remote_url, class: link_class
  end
end
