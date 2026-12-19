require "test_helper"

class OpportunitiesTest < ActionDispatch::IntegrationTest
  setup do
    Source.configure!
    @data = { title: "Curso Salesforce sintético", category: "course", cost: "free",
      url: "https://example.org/curso?utm_medium=test", description: "<script>bad()</script>Teste", levels: [] }
  end

  test "manual educational item, filters, edit, favorite, archive, restore and deletion" do
    get new_opportunity_path
    assert_response :success
    post opportunities_path, params: { opportunity: @data.merge(title: "JavaScript") }
    assert_response :unprocessable_entity
    post opportunities_path, params: { opportunity: @data.merge(url: "javascript:bad") }
    assert_response :unprocessable_entity
    post opportunities_path, params: { opportunity: @data }
    assert_response :redirect
    follow_redirect!
    assert_response :success
    assert_select "h1", @data[:title]
    assert_not_includes response.body, "bad()"
    item = Opportunity.sole
    assert_equal "unknown", item.availability
    post opportunities_path, params: { opportunity: @data.merge(url: "https://example.org/curso") }
    assert_response :unprocessable_entity
    get edit_opportunity_path(item)
    assert_response :success
    patch opportunity_path(item), params: { opportunity: @data.merge(organization: "Instituição sintética"), confirm: "1" }
    assert_response :redirect
    assert_equal "Instituição sintética", item.reload.organization
    get learning_path(filters: { cost: "free", category: ["course"], q: "Salesforce" })
    assert_select ".result-title", @data[:title]
    get root_path
    assert_select "a", @data[:title]
    %w[favorite view archive].each do |action|
      patch organize_opportunity_path(item), params: { operation: action, confirm: "1" }
      assert_response :redirect
    end
    assert item.reload.viewed_at
    get opportunities_path(filters: { saved: 1, state: "archived", source: "manual" })
    assert_select ".result-title", @data[:title]
    patch organize_opportunity_path(item), params: { operation: "archive", confirm: "1" }
    assert_nil item.reload.archived_at
    delete opportunity_path(item)
    assert_response :unprocessable_entity
    delete opportunity_path(item), params: { confirm: "1" }
    assert_empty Opportunity.all
  end

  test "preferences are optional and immutable, source selection is explicit" do
    profile = Profile.create!(id: 1, seniorities: ["Júnior"], preferences: { "Modalidade" => ["Remoto"], "País" => "Brasil" })
    post opportunities_path, params: { opportunity: @data.merge(country: "BR", work_mode: "Remoto", levels: ["Júnior"]) }
    get opportunities_path(profile: 1)
    assert_select ".result-title", @data[:title]
    post search_opportunities_path, params: { intent: "filter", filters: { levels: ["Pleno"] } }
    follow_redirect!
    assert_select ".result-title", count: 0
    assert_equal ["Júnior"], profile.reload.seniorities
    assert_equal 0, SearchRun.count
    patch toggle_source_opportunities_path, params: { key: "ciandt", enabled: 1 }
    source = Source.find_by!(key: "ciandt")
    assert source.enabled?
    source.update!(retry_at: 1.minute.from_now)
    post search_opportunities_path, params: { intent: "collect", boards: ["ciandt"] }
    follow_redirect!
    assert_response :success
    assert_includes response.body, "Aguarde até"
    assert_equal "failed", SearchRun.sole.state
  end
end
