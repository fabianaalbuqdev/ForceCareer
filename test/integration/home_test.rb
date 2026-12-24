require "test_helper"

class HomeTest < ActionDispatch::IntegrationTest
  test "home offers one search and optional resume" do
    get root_path
    assert_response :success
    assert_select 'html[lang="pt-BR"]'
    assert_select 'script[type="importmap"]'
    assert_select 'link[href*="tailwind"]'
    assert_select "main h1", /Encontre sua próxima/
    assert_select "#resume-picker input[type=file]"
    assert_select "#start-search .launch-search", count: 1
    assert_select "#start-search input[name='groups[]'][checked]", count: 6
  end

  test "previous links lead to results and settings" do
    get learning_path
    assert_response :success
    get compatibility_path
    follow_redirect!
    assert_select "main h1", "Resultados"
    get automations_path
    follow_redirect!
    assert_select "main h1", "Configurações"
  end

  test "every sidebar destination renders the shell and its active link" do
    paths = [ root_path, profile_path, opportunities_path, applications_path, settings_path ]
    paths.each do |path|
      get path
      assert_response :success
      assert_select "title", / · Fabi Force$/
      assert_select ".brand a[aria-label='Fabi Force'] span", "Fabi Force"
      assert_select "header button[data-shell-target=theme]"
      assert_select "nav a", count: paths.size
      assert_select "nav a[aria-current=page][href=?]", path
      assert_select "main h1", count: 1
    end
  end
end
