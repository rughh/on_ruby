# frozen_string_literal: true

class User < ApplicationRecord
  include Slug
  extend ApiHandling
  slugged_by(:nickname)
  expose_api :id, :nickname, :name, :image, :url, :github, :freelancer, :available

  validates :nickname, :name, :image, presence: true
  validates :nickname, uniqueness: true
  validates :github, uniqueness: true, allow_blank: true
  validates :github, format: { with: /\A(\w|-)+\z/, allow_blank: true }

  has_many :authorizations, dependent: :destroy
  has_many :participants, -> { order(created_at: :desc) }, dependent: :destroy
  has_many :materials, -> { order(created_at: :desc) }, dependent: :destroy
  has_many :topics, -> { order(created_at: :desc) }, dependent: :destroy
  has_many :likes, -> { order(created_at: :desc) }, dependent: :destroy
  has_many :participations, through: :participants, source: :event
  has_many :liked_topics, through: :likes, source: :topic
  has_many :events, -> { order(created_at: :desc) }, dependent: :nullify

  scope :organizers, -> { where(nickname: Whitelabel[:organizers]) }
  scope :ordered,    -> { order(updated_at: :desc) }
  scope :public_profiles, -> { where(public_profile: true) }
  scope :peers,      -> { ordered.where(id: Participant.joins(:event).select(:user_id)) }

  # Another order every day, but the same for the whole day. Otherwise people would show up twice or
  # not at all when you go through the pages. Postgres turns the id and the date into a number that
  # looks random, but is always the same for the same input.
  scope :shuffled,   -> { reorder(Arel.sql("hashint8extended(users.id, #{Date.current.strftime('%Y%m%d')})")) }

  # append the per-label topic and participation counts as extra columns
  scope :with_counts, lambda {
    select(
      arel_table[Arel.star],
      Topic.where(Topic.arel_table[:user_id].eq(arel_table[:id]))
           .select(Arel.star.count).arel.as('topics_count'),
      Participant.joins(:event).where(Participant.arel_table[:user_id].eq(arel_table[:id]))
                 .select(Arel.star.count).arel.as('participations_count')
    )
  }

  def topics_count = has_attribute?(:topics_count) ? self[:topics_count] : topics.count

  def participations_count = has_attribute?(:participations_count) ? self[:participations_count] : participations.count

  def participates?(event)
    participants.any? { |participant| participant.event_id == event.id }
  end

  def participation(event)
    participants.where(event_id: event.id).first
  end

  def url
    return unless url = self[:url]
    return if url.blank?

    url =~ %r{\Ahttps?://.+} ? url : "http://#{url}"
  end

  def salt
    authorizations.first.uid
  end

  def organizer?
    Whitelabel[:organizers].include? nickname
  end

  # The flag only counts in the communities somebody organizes, super admins have access to all
  def admin?
    super_admin? || (super && organizer?)
  end

  def update_from_auth!(hash)
    send :"handle_#{hash['provider']}_attributes", hash
    save! if changed?
    self
  end

  def handle_github_attributes(hash)
    assign_attributes(map_github_attributes(hash))
  end

  def handle_google_oauth2_attributes(hash)
    assign_attributes(map_google_oauth2_attributes(hash))
  end

  def handle_email_attributes(hash)
    assign_attributes(map_email_attributes(hash))
  end

  def hash_for_email(email)
    Digest::SHA256.new.hexdigest(email)
  end

  def nickname_from_email(email)
    hash_for_email(email) if email.present?
  end

  def hide_nickname?
    nickname == nickname_from_email(email)
  end

  EMPTY_NAME = '********'

  def name_from_email(_email)
    EMPTY_NAME
  end

  def image_from_email(email)
    "https://www.gravatar.com/avatar/#{hash_for_email(email)}"
  end

  def with_provider?(provider)
    authorizations.map(&:provider).include?(provider)
  end

  def missing_name?
    name == EMPTY_NAME
  end

  def display_name
    missing_name? ? '-' : name
  end

  class DuplicateNickname < StandardError
    attr_reader :nickname

    def initialize(nickname)
      @nickname = nickname
    end
  end

  class << self
    def create_from_hash!(hash)
      attrs = attributes_from_auth(hash)
      create!(attrs)
    rescue ActiveRecord::RecordInvalid => e
      raise if e.record.errors[:nickname].blank?

      create!(attrs.merge(nickname: SecureRandom.hex(16)))
    end

    def attributes_from_auth(hash)
      user = new
      case hash['provider']
      when 'github'        then user.map_github_attributes(hash)
      when 'google_oauth2' then user.map_google_oauth2_attributes(hash)
      when 'email'         then user.map_email_attributes(hash)
      else raise ArgumentError, "Unknown provider: #{hash['provider']}"
      end
    end

    def authenticated_with_token(id, stored_salt)
      user = find_by(id:)
      user && user.salt == stored_salt ? user : nil
    end
  end

  def map_github_attributes(hash)
    result = {}
    result[:nickname]     = hash['info']['nickname'] unless nickname
    result[:github]       = hash['info']['nickname']
    result[:email]        = hash['info']['email'] unless email
    result[:name]         = hash['info']['name'].presence || hash['info']['nickname']
    result[:image]        = hash['info']['image']
    result[:url]          = hash['info']['urls']['Blog'] || hash['info']['urls']['GitHub'] unless url
    result[:description]  = hash['extra']['raw_info']['bio'] unless description
    result[:location]     = hash['extra']['raw_info']['location']
    result
  end

  def map_google_oauth2_attributes(hash)
    result = {}
    result[:nickname] = hash['info']['name'] unless nickname
    result[:email]    = hash['info']['email'] unless email
    result[:name]     = hash['info']['name']
    result[:image]    = hash['info']['image']
    result
  end

  def map_email_attributes(hash)
    received_email = hash['info']['email']
    result = {}
    result[:nickname] = nickname_from_email(received_email) unless nickname
    result[:name]     = name_from_email(received_email) unless name
    result[:image]    = image_from_email(received_email) unless image
    result[:email]    = received_email
    result
  end
end
