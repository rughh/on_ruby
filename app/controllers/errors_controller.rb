# frozen_string_literal: true

# Renders the errors nobody rescued, see config.exceptions_app. It has to work without the
# database, so it is not an ApplicationController.
class ErrorsController < ActionController::Base # rubocop:disable Rails/ApplicationController
  include LocaleDetection
  include ErrorPages

  skip_forgery_protection

  # The query or the content of the request may be what caused the error, so leave them out
  def self.call(env)
    broken = env.keys.grep(/\A(rack\.request|action_dispatch\.request)\./)
    action(:show).call(env.except(*broken).merge('REQUEST_METHOD' => 'GET', 'QUERY_STRING' => '', 'rack.input' => StringIO.new))
  rescue StandardError => e
    Rails.logger.error("error page failed: #{e.message}")
    [500, { 'content-type' => 'text/html; charset=utf-8' }, [Rails.public_path.join('500.html').read]]
  end

  # Rails calls this with the status as path, like /404
  def show
    render_error(request.path_info.delete_prefix('/').to_i)
  end

  def not_found
    render_error(404)
  end
end
