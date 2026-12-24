require 'spec_helper'

describe MainDomainConstraint do
  it 'matches the right domain' do
    ['onruby.de', 'onruby.eu', 'www.onruby.de', 'www.onruby.test', 'www.onruby.org', 'www.onruby.co'].each do |host|
      request = OpenStruct.new(host:)
      expect(subject.matches?(request)).to be_truthy
    end
    ['hamburg.onruby.de', 'www.rug-b.de', 'www.onruby.de.example.com'].each do |host|
      request = OpenStruct.new(host:)
      expect(subject.matches?(request)).to be_falsey
    end
  end
end
