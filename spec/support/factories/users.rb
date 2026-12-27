FactoryBot.define do
  factory :user do
    name      { Faker::Name.name }
    nickname  { Faker::Name.name.downcase.tr(' ', '_') }
    github    { Faker::Name.name.gsub(/\W/, '-') }
    email     { Faker::Internet.email }
    image     { 'http://www.onruby.de/assets/labels/hamburg.png' }

    trait :with_authorization do
      after(:create) { |user| create(:authorization, user:) }
    end
  end

  factory :admin_user, parent: :user do
    nickname { Whitelabel[:organizers].first }
    admin { true }
    super_admin { false }
  end

  factory :super_admin_user, parent: :user do
    admin { true }
    super_admin { true }
  end

  factory :organizer_user, parent: :user do
    after(:create) { |user| create(:event, user:) }
  end

  factory :participant_user, parent: :user do
    after(:create) { |user| create_list(:participant, 1, user:) }
  end
end
