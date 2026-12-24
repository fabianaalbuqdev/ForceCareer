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
    assert_select "a", "Ver resultados anteriores"
    get opportunities_path(filters: { category: ["course"] })
    assert_select "details:not([open]) summary", "Filtros avançados"
    patch organize_opportunity_path(item), params: { list: 1, operation: "favorite", page: 1, filters: { category: ["course"] } }
    follow_redirect!
    assert_select "button", "Remover dos favoritos"
    assert_select "input[name='filters[category][]'][checked][value=course]"
    get opportunities_path(filters: { category: ["job"] })
    assert_select "a", "Ver todas as oportunidades Salesforce"
    assert_select "a[href=?]", opportunities_path, text: "Limpar filtros"
    %w[view archive].each do |action|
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
    get settings_path(section: "history")
    assert_includes response.body, "Aguarde até"
    assert_equal "failed", SearchRun.sole.state
  end

  test "home preserves precise objectives and updates levels without network" do
    profile = Profile.create!(id: 1, preferences: { "Objetivos" => ["Estágios"], "Modalidade" => ["Remoto"] })
    Source.automated.update_all(enabled: false)
    post search_opportunities_path, params: { intent: "home", groups: ["jobs"], resume_id: -1 }
    assert_redirected_to root_path
    post search_opportunities_path, params: { intent: "home", seniorities: ["Pleno"] }
    assert_redirected_to root_path
    assert_empty profile.reload.seniorities
    post search_opportunities_path, params: { intent: "home", groups: ["jobs"], seniorities: ["Pleno", "Júnior"] }
    follow_redirect!
    assert_select "main h1", "Resultados"
    assert_includes response.body, "catálogo local"
    assert_empty SearchRun.all
    assert_equal ["Estágios"], profile.reload.preferences["Objetivos"]
    assert_equal ["Remoto"], profile.preferences["Modalidade"]
    get root_path
    assert_select "input[name='seniorities[]'][checked]", count: 2
    assert_select "input[name='groups[]'][checked]", count: 1
    Source.find_by!(key: "ciandt").update!(retry_at: 1.hour.from_now)
    post search_opportunities_path, params: { intent: "home", groups: ["courses"], activate: ["ciandt"] }
    follow_redirect!
    assert_includes response.body, "Nenhuma fonte pôde"
    assert_equal "failed", SearchRun.sole.state
    assert_empty profile.reload.seniorities
    assert_equal ["ciandt"], Source.automated.where(enabled: true).pluck(:key)
  end

  test "zero matches explains level filters without modifying preferences or activating boards" do
    profile = Profile.create!(id: 1, seniorities: ["Júnior"])
    post opportunities_path, params: { opportunity: @data.merge(category: "job", levels: ["Sênior"]) }
    get opportunities_path(filters: { levels: ["Júnior"], category: ["job"] })
    assert_select "h3", "Nenhum resultado para os níveis selecionados"
    assert_select "a[href=?]", settings_path(section: "sources"), text: "Revisar fontes de pesquisa"
    assert_select "a[href=?]", opportunities_path(filters: { category: ["job"] }), text: /sem filtrar por nível \(1\)/
    assert_equal ["Júnior"], profile.reload.seniorities
    assert_empty Source.automated.where(enabled: true)
  end
end
