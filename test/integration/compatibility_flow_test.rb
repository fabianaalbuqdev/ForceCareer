require "test_helper"
require_relative "../document_samples"

class CompatibilityFlowTest < ActionDispatch::IntegrationTest
  include DocumentSamples

  setup do
    Source.configure!
    Source.automated.update_all(enabled: false)
    @profile = Profile.create!(id: 1)
    @job = Opportunity.create!(title: "Salesforce Developer", category: "job", evidence: "Salesforce",
      requirements: "Obrigatório: Apex e SOQL", levels: ["Júnior"])
    @blobs = []
  end
  teardown { @blobs.each { |blob| blob.service.delete(blob.key) } }

  def search(**options)
    post search_opportunities_path, params: { intent: "home", seniorities: ["Júnior"], groups: ["jobs"] }.merge(options)
    follow_redirect!
    assert_response :success
  end

  test "one action, review profile, rank, explain and disable without network" do
    search
    assert_includes response.body, "não analisadas"
    %w[Apex SOQL].each { |term| ProfileSkill.confirm_from!(@profile, term, "manual") }
    other = @job.dup
    other.update!(requirements: "Obrigatório: MuleSoft", title: "Salesforce Integration")
    search
    assert_select ".result-title", count: 2
    assert_equal @job.title, css_select(".result-title").first.text
    assert_includes response.body, "100/100"
    assert_includes response.body, "Vale priorizar a candidatura"
    get opportunity_path(@job)
    assert_select "summary", /Metodologia/
    assert_includes response.body, "Obrigatório: Apex e SOQL"
    search(skip_analysis: 1)
    assert_not_includes response.body, "100/100"
    assert_empty SearchRun.all
  end

  test "only selected resume, reviewed text, no contact data displayed" do
    ["Apex", "SOQL"].each do |term|
      post profile_resumes_path, params: { document: upload(pdf(term)) }
      file = @profile.resumes.newest.first!
      @blobs << file.document.blob
      file.update!(state: "reviewed", reviewed_text: "#{term} private@example.org")
    end
    search(resume_id: @profile.resumes.order(:id).first.id)
    get opportunity_path(@job)
    assert_includes response.body, "Currículo v1"
    assert_not_includes response.body, "private@example.org"
    assert_select "strong", /Apex · Evidência parcial/
    assert_select "strong", /SOQL · Não identificado/
    search(resume_id: @profile.resumes.order(:id).last.id)
    get opportunity_path(@job)
    assert_select "strong", /SOQL · Evidência parcial/
    assert_select "strong", /Apex · Não identificado/
  end

  test "educational results, explicit participation answers and recalculation" do
    patch profile_path, params: { tab: "preferences", settings: "1", preferences: { "Inglês fluente" => "Não" } }
    assert_equal "Não", @profile.reload.preferences["Inglês fluente"]
    @job.update!(requirements: "Inglês fluente obrigatório. Obrigatório: Apex")
    course = Opportunity.create!(category: "bootcamp", title: "Bootcamp Salesforce · Apex", evidence: "Salesforce", cost: "free")
    search
    assert_includes response.body, "Há um requisito obrigatório"
    assert_select "a[href=?]", opportunity_path(course)
    get opportunities_path(filters: { sort: "education" })
    assert_equal course.title, css_select(".result-title").first.text
    get opportunity_path(course)
    assert_includes response.body, "Relevância educacional"
    assert_not_includes response.body, "/100"
    get opportunity_path(@job)
    assert_select "a[href=?]", opportunity_path(course)
    ProfileSkill.confirm_from!(@profile, "Apex", "manual")
    get opportunity_path(@job)
    assert_select "a[href=?]", opportunity_path(course), count: 0
  end

  test "generic architecture roles explain limited Salesforce relevance and show experience" do
    ProfileSkill.confirm_from!(@profile, "SQL", "manual")
    @job.update!(title: "Software Architect", location: "Brazil", country: "Brasil", work_mode: "Remoto",
      requirements: nil, description: "With 30 years of experience in technology, we deliver solutions.\nWhat we're looking for\n5+ years in architecture, including 2 years designing solutions.\nIntegration with platforms such as SAP, Salesforce or ServiceNow.")
    search
    assert_select ".guidance-low strong", "Baixa prioridade para sua busca"
    assert_includes response.body, "5+ years in architecture"
    assert_not_includes response.body, "30 years of experience"
    assert_not_includes response.body, "Brazil · Brasil"
    assert_select ".result-card p", /Remoto no Brasil/
  end
end
