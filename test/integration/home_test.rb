require "test_helper"

class HomeTest < ActionDispatch::IntegrationTest
  test "root renders the local Portuguese landing page" do
    get root_path
    assert_response :success
    assert_select 'html[lang="pt-BR"]'
    assert_select "h1", "ForceCareer"
    assert_select "main p", "Projeto em desenvolvimento"
    assert_select 'script[type="importmap"]'
    assert_select 'link[href*="tailwind"]'
  end
end
