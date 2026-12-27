# frozen_string_literal: true

require 'uri'

class ImagesController < ActionController::Base
  PUBLIC_MOUNTS = {
    'User' => :image,
  }

  def show
    http_cache_forever(public: true) do
      model_name = params[:model_name]
      attribute_name = PUBLIC_MOUNTS[model_name]
      head(:not_authorized) and return unless attribute_name

      filename = params[:filename]
      model_class = model_name.constantize
      model = model_class.find(params[:model_id])
      url = model.send(attribute_name)

      if url.present?
        URI.open(source(url)) do |f|
          send_data(f.read, filename:, disposition: :inline, content_type: f.content_type)
        end
      else
        Rails.logger.warn("there is no uploaded file for params #{params}")

        send_default_image
      end
    end
  rescue
    Rails.logger.warn("an error coccured dispatching image with params #{params}: #{$ERROR_INFO}")

    send_default_image
  end

  private

  # Without a picture, Gravatar would send its own logo
  def source(url)
    uri = URI.parse(url)
    uri.query = URI.encode_www_form(d: 404, s: 200) if uri.host.to_s.end_with?('gravatar.com')
    uri.to_s
  end

  # Only for a day, because the picture may be there tomorrow
  def send_default_image
    response.headers.delete('ETag')
    response.headers.delete('Last-Modified')
    response.cache_control.replace(public: true, max_age: 1.day)
    send_file(Rails.root.join('app/assets/images/birds/bullfinch_avatar.png').to_s, filename: 'bird.png', disposition: :inline, content_type: 'image/png')
  end
end
