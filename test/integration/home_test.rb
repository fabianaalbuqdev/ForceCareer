require "test_helper"

class HomeTest < ActionDispatch::IntegrationTest
  test "dashboard presents empty states and local assets" do
    get root_path
    assert_response :success
    assert_select 'html[lang="pt-BR"]'
    assert_select 'script[type="importmap"]'
    assert_select 'link[href*="tailwind"]'
    assert_select "main h1", "Sua carreira Salesforce começa aqui."
    assert_select ".hero p", /Fabi Force/
    assert_equal FabiForce::Application, Rails.application.class
    assert_select ".metric strong", text: "—", count: 4
    assert_select ".empty", count: 4
    assert_select ".hero a[href=?]", opportunities_path
  end

  test "every sidebar destination renders the shell and its active link" do
    paths = [ root_path, profile_path, opportunities_path, applications_path,
      learning_path, compatibility_path, automations_path, settings_path ]
    paths.each do |path|
      get path
      assert_response :success
      assert_select "title", / · Fabi Force$/
      assert_select ".brand a[aria-label='Fabi Force'] span", "Fabi Force"
      assert_select "header button[data-shell-target=theme]"
      assert_select "nav a", count: paths.size
      assert_select "nav a[aria-current=page][href=?]", path
      assert_select "main h1", count: 1
      next if [root_path, profile_path, opportunities_path, learning_path].include?(path)

      assert_select ".badge", "Em desenvolvimento"
      assert_select "main a[href=?]", root_path
    end
  end
end
