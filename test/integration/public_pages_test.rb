require "test_helper"

class PublicPagesTest < ActionDispatch::IntegrationTest
  test "sos page works without an account and lists crisis lines" do
    get sos_path
    assert_response :success
    assert_select "[data-controller=breathing]"
    assert_select "[data-controller=grounding] [data-grounding-target=object]", 11
    assert_select "a[href='tel:112']"
    assert_select "a[href='tel:88002000122']"
  end

  test "every page has the emergency button in the header" do
    [ root_path, assessments_path, stories_path, about_path ].each do |path|
      get path
      assert_response :success
      assert_select "header a.sos-button[href='#{sos_path}']"
    end
  end
end
