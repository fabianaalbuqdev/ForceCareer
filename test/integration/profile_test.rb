require "test_helper"
require_relative "../document_samples"

class ProfileTest < ActionDispatch::IntegrationTest
  include DocumentSamples

  setup { @blobs = [] }
  teardown { @blobs.each { |blob| blob.service.delete(blob.key) } }

  test "first entry creates local profile and duplicate or invalid updates leave it intact" do
    post profile_entries_path, params: { tab: "profile_skills", entry: { name: "LWC", desired: "1" } }
    assert_response :redirect
    post profile_entries_path, params: { tab: "profile_skills", entry: { name: "Lightning Web Components", confirmed: "1" } }
    assert_response :unprocessable_entity
    assert_not ProfileSkill.sole.confirmed?
    assert ProfileSkill.sole.desired?
    patch profile_path, params: { profile: { email: "inválido" } }
    assert_response :unprocessable_entity
    assert_nil Profile.local.email
    delete profile_path, params: { confirm: "1" }
    assert_empty Skill.all
    patch profile_path, params: { profile: { full_name: "Novo teste" } }
    assert_equal 1, Profile.sole.id
  end

  test "manual profile, preferences, records and dashboard" do
    ProfilesHelper::TABS.each_key do |tab|
      get profile_path(tab: tab)
      assert_response :success
    end
    patch profile_path, params: { profile: { full_name: "Pessoa Fictícia", linkedin: "javascript:bad" } }
    assert_response :unprocessable_entity
    assert_not Profile.exists?
    patch profile_path, params: { profile: { full_name: "Pessoa Fictícia" } }
    assert_response :redirect
    patch profile_path, params: { profile: { display_name: "Teste local" } }
    patch profile_path, params: { tab: "preferences", seniorities: %w[Estágio Júnior Pleno], specialties: ["Salesforce QA"], preferences: { "Idiomas" => ["Inglês"] } }
    assert_equal %w[Estágio Júnior Pleno], Profile.local.seniorities
    assert_equal ["Inglês"], Profile.local.preferences["Idiomas"]
    assert_equal ["Salesforce QA"], Profile.local.specialties.pluck(:name)
    get profile_path
    assert_select "h3", "Teste local"
    { experiences: { company: "Fictícia", position: "Teste" }, educations: { institution: "Fictícia", course: "Teste" },
      certifications: { name: "Fictícia", kind: "Badge" }, profile_skills: { name: "LWC", confirmed: "1" } }.each do |tab, values|
      post profile_entries_path, params: { tab: tab, entry: values }
      assert_response :redirect
      follow_redirect!
      assert_response :success
      record = Profile.local.public_send(tab).sole
      patch profile_entry_path(record), params: { tab: tab, entry: values }
      assert_response :redirect
      delete profile_entry_path(record), params: { tab: tab, confirm: "1" }
      assert_response :redirect
      assert_empty Profile.local.public_send(tab)
    end
    delete profile_path, params: { confirm: "1" }
    assert_not Profile.exists?
  end

  test "versions, manual interests, review, download and purge" do
    patch profile_path, params: { tab: "preferences", seniorities: %w[Estágio Júnior] }
    patch profile_path, params: { profile: { full_name: "Anterior" } }
    get profile_path(tab: "resumes")
    post profile_resumes_path, params: { document: upload(docx, "docx") }
    assert_response :redirect
    follow_redirect!
    assert_response :success
    first = Resume.sole
    @blobs << first.document.blob
    assert_equal "needs_review", first.state
    assert_equal "Pessoa Fictícia", first.suggestions["full_name"]
    outsider = open_session
    outsider.post download_profile_resume_path(first)
    assert_equal 403, outsider.response.status
    assert_equal "Anterior", Profile.local.full_name
    assert_empty ProfileSkill.all
    patch review_profile_resume_path(first), params: { review: { revision: "antiga", selected: ["full_name"], fields: { full_name: "Descartar" } } }
    assert_response :unprocessable_entity
    assert_equal "Anterior", Profile.local.full_name
    patch review_profile_resume_path(first), params: { review: { revision: Profile.local.updated_at.iso8601(6), selected: ["email"], fields: { email: "revisado@example.invalid", full_name: "Ignorar" },
      accepted: ["0"], skills: { "0" => "Apex" }, notes: "Revisado" } }
    assert_response :redirect
    assert_equal "Anterior", Profile.local.full_name
    assert_equal "revisado@example.invalid", Profile.local.email
    assert_equal "Apex", Profile.local.skills.sole.name
    assert first.reload.is_default
    post download_profile_resume_path(first)
    assert_response :success
    assert_equal first.document.download, response.body.b
    post profile_resumes_path, params: { document: upload(pdf) }
    second = Resume.newest.first
    @blobs << second.document.blob
    assert_equal 2, second.version
    assert_includes second.extracted_text, "Apex"
    assert_equal first, Profile.local.active_resume
    patch review_profile_resume_path(second), params: { review: { notes: "Apex" } }
    patch activate_profile_resume_path(second)
    assert_equal second, Profile.local.active_resume
    delete profile_resume_path(second)
    assert_response :unprocessable_entity
    delete profile_resume_path(second), params: { confirm: "1" }
    assert_not @blobs.last.service.exist?(@blobs.last.key)
    assert_equal first, Resume.sole
    assert_equal %w[Estágio Júnior], Profile.local.seniorities
    assert_equal "revisado@example.invalid", Profile.local.email
  end

  test "textless PDF fails clearly and retry keeps version" do
    post profile_resumes_path, params: { document: upload(pdf("")) }
    resume = Resume.sole
    @blobs << resume.document.blob
    assert_equal "failed", resume.state
    post retry_read_profile_resume_path(resume)
    assert_equal resume, Resume.sole
    assert_equal "failed", resume.reload.state
  end

  test "upload in home picker leaves review pending" do
    post profile_resumes_path, params: { home: "1", document: upload(pdf) }, headers: { "Turbo-Frame" => "resume-picker" }
    resume = Resume.sole
    @blobs << resume.document.blob
    assert_redirected_to root_path(resume: resume.id)
    follow_redirect!
    assert_select "#resume-picker input[name=resume_id][value=?]", resume.id.to_s
    assert_select "#resume-picker a", "Visualizar e revisar"
    assert_not resume.is_default?
    get profile_path(tab: "resumes")
    assert_response :success
  end

  test "invalid uploads are rejected" do
    [upload(""), upload("MZ"), upload(docx), upload("%PDF-bad"), upload("PK\x03\x04bad", "docx")].each do |file|
      post profile_resumes_path, params: { document: file }
      assert_response :redirect
      assert flash[:alert]
      assert_empty Resume.all
    end
  end
end
