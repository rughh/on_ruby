module CapybaraHelper
  # Real browsers tell where a request comes from, see OmniAuth::SameOriginProtection
  def driven_by_rack_test
    driven_by :rack_test, options: { headers: { 'HTTP_SEC_FETCH_SITE' => 'same-origin' } }
  end
end

RSpec.configure { |config| config.include CapybaraHelper, type: :system }
