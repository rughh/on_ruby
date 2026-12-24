# frozen_string_literal: true

class MainDomainConstraint
  def matches?(request)
    request.host.match?(/\A(www\.)?onruby\.\w+\z/)
  end
end
