# frozen_string_literal: true

class Event < ApplicationRecord
  include Slug
  extend ApiHandling
  expose_api :id, :name, :description, :date, :location_id, :user_id, :topics, :materials, :location, participants: :public_participants

  belongs_to :location, optional: true
  belongs_to :user

  has_many :participants
  has_many :users, through: :participants
  has_many :topics
  has_many :materials

  validates :user, :name, :description, :date, presence: true
  validates :name, uniqueness: { scope: :label }

  accepts_nested_attributes_for :materials
  accepts_nested_attributes_for :topics

  after_commit -> { DiscordEventSyncJob.perform_later(label, id) }

  default_scope       -> { for_label(Whitelabel[:label_id]) }

  scope :for_label,   ->(label) { unscoped.where(label:) }
  scope :with_topics, -> { joins(:topics).distinct }
  scope :current,     -> { where(date: Date.current.beginning_of_day..).limit(1).order(date: :asc) }
  scope :latest,      -> { where(date: ...Date.current.beginning_of_day).order(date: :desc) }
  scope :unpublished, -> { where(published: nil) }
  scope :ordered,     -> { order(date: :desc) }

  def public_participants = participants.joins(:user).merge(User.public_profiles)

  def end_date
    date + 2.hours
  end

  def closed?
    limit.present? && participants.count >= limit
  end

  def particpate(user)
    return false if users.include? user

    !!participants.create!(user:)
  end

  class << self
    # The planned events of several communities, the default scopes only know the current one
    def upcoming_in(labels)
      Location.unscoped do
        Topic.unscoped do
          unscoped.where(label: labels.map(&:label_id), date: 2.hours.ago..).order(:date).includes(:location, topics: :user).load
        end
      end
    end

    def duplicate!
      latest  = Event.last
      date    = Whitelabel[:next_event_date] || infer_next_date_from(latest.date)
      Event.new.tap do |it|
        it.name         = "#{I18n.tw('name')} - #{I18n.l date, locale: :de, format: :month}"
        it.date         = date
        it.user         = latest.user
        it.location     = latest.location
        it.description  = latest.description
        it.save!
      end
    end

    def infer_next_date_from(date)
      candidate = date.dup
      candidate = candidate.advance(months: 1).beginning_of_week(:sunday).advance(days: date.wday).change(hour: date.hour, min: date.min) while candidate <= Time.current
      candidate
    end

    def stats(size: 10)
      stats = Event.limit(size).map { |event| [event.participants.count, event.topics.count] }
      {
        participants: stats.empty? ? 0 : stats.map(&:first).sum / stats.size,
        topics: stats.empty? ? 0 : stats.map(&:last).sum / stats.size,
      }
    end
  end
end
