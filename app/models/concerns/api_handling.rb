# frozen_string_literal: true

module ApiHandling
  # expose_api :id, participants: :public_participants
  def expose_api(*fields, **renamed_fields)
    acts_as_api

    api_accessible :ios_v1 do |template|
      fields.each { |field| template.add field }
      renamed_fields.each { |name, field| template.add field, as: name }
    end
  end
end
