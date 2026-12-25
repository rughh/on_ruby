# frozen_string_literal: true

class SessionsController < ApplicationController
  include WithEmailAuth
  include Design2026
  include Attending

  helper_method :event_to_attend

  def offline_login
    user = User.find_by(nickname: params[:nickname])
    sign_in(user)

    redirect_to root_path, notice: 'Offline Login!'
  end

  def index
    redirect_to event_to_attend if signed_in? && event_to_attend
  end

  def create
    begin
      auth = request.env['omniauth.auth']
      authorization = Authorization.handle_authorization(user_to_connect(auth), auth)
      sign_in(authorization.user)
      user_name = current_user.missing_name? ? '' : current_user.name
      options = event_to_attend ? attend(event_to_attend) : { notice: t('flash.logged_in', name: user_name) }
    rescue User::DuplicateNickname => e
      options = { alert: t('flash.duplicate_nick', name: e.nickname) }
    end

    destination = current_user.missing_name? ? edit_user_path(current_user) : request.env['omniauth.origin'].presence || event_to_attend || root_path
    redirect_to destination, options
  end

  def destroy
    sign_out

    redirect_to root_path, notice: flash[:notice] || t('flash.logged_out')
  end

  def failure
    error = request.env['omniauth.error']
    Appsignal.report_error(error) if error

    redirect_to root_path, alert: t('flash.login_error')
  end

  # The event somebody wants to attend, but had to sign in first. OmniAuth keeps it in the session.
  # Links in emails may be opened in another browser, so they contain it themselves.
  private def event_to_attend
    return @event_to_attend if defined?(@event_to_attend)

    param = params[:attend] || request.env.dig('omniauth.params', 'attend') || request.env.dig('omniauth.auth', 'extra', 'attend')
    event = Event.find_by(id: param.to_s[/\d+\z/])
    @event_to_attend = (event if event&.end_date&.future?)
  end

  # Signing in while being signed in adds the login to the profile. Anybody can send a link from an
  # email to somebody else though, so it only counts for the person who asked for it. Otherwise
  # opening the link of an attacker would give them access to the profile.
  private def user_to_connect(auth)
    return current_user unless auth['provider'] == 'email'

    current_user if signed_in? && auth.dig('extra', 'user_id') == current_user.id
  end
end
