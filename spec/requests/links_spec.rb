# frozen_string_literal: true

require 'spec_helper'

# Follows every link to our own pages, starting at the home page
RSpec.describe 'Links' do
  let(:event) { create(:event, name: 'Ruby Meetup') }

  before do
    create(:topic, event:)
    create(:topic, event: nil)
    create(:participant, event:)
  end

  def own_paths
    links = Nokogiri::HTML(response.body).css('a[href]').pluck('href')
    links
      .map { |href| href.delete_prefix("http://#{host}").sub(/#.*/, '') }
      .select { |href| href.match?(%r{\A/(?!/)}) }
  end

  # Signing out comes last, because it changes all other pages
  def broken_links(start)
    todo = [start]
    seen = Set.new(todo)
    broken = []
    while (path = todo.shift)
      get path
      broken << "#{response.status} #{path}" if response.status >= 400
      next unless response.media_type == 'text/html' && response.successful?

      new_paths = own_paths.reject { |link| link.include?('destroy_session') || seen.include?(link) }.uniq
      seen.merge(new_paths)
      todo.concat(new_paths)
    end
    broken
  end

  { 'the old design' => false, 'the new design' => true }.each do |name, switched_on|
    describe "in #{name}" do
      before { allow(Whitelabel.labels.first).to receive(:design_2026?).and_return(switched_on) }

      it 'work for visitors' do
        expect(broken_links('/de')).to be_empty
      end

      it 'work for admins' do
        login_as(create(:admin_user))

        expect(broken_links('/de')).to be_empty
      end

      it 'sign out', :aggregate_failures do
        login_as(create(:user))
        get '/de'
        get(own_paths.find { |link| link.include?('destroy_session') })

        expect(response).to redirect_to('/de')
        expect(session[:user_id]).to be_nil
      end
    end
  end
end
