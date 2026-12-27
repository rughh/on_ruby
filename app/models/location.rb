# frozen_string_literal: true

class Location < ApplicationRecord
  include Slug
  extend ApiHandling
  expose_api :id, :name, :url, :virtual, :city, :street, :house_number, :zip, :wheelmap_id

  geocoded_by :geo_coder_address, latitude: :lat, longitude: :long
  after_validation :geocode, unless: :virtual?

  has_many :events
  has_many :jobs

  validates :name, :url, presence: true
  validates :city, :street, :house_number, :zip, presence: true, unless: :virtual?
  validates :url, length: { maximum: 255 }

  scope :ordered, -> { order(name: :asc) }
  # Not the ones that only have a job or never hosted a meetup
  scope :hosting, -> { where(id: Event.select(:location_id)) }
  # The last 24 months and what is planned, or all of them if there was nothing
  scope :recent, -> { where(id: Event.where(date: 24.months.ago.beginning_of_day..).select(:location_id)).presence || hosting }
  default_scope -> { where(label: Whitelabel[:label_id]) }

  def geo_coder_address
    "#{street} #{house_number}, #{zip} #{city}, #{country}"
  end

  def country
    Whitelabel.find_label(label).country
  end

  def address
    "#{street} #{house_number}, #{zip} #{city}"
  end

  def nice_url
    URI.parse(url).host
  end
end
