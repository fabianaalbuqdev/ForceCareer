require "test_helper"

class CompatibilityTest < ActiveSupport::TestCase
  setup do
    @profile = Profile.create!(id: 1, seniorities: ["Júnior"])
    @job = Opportunity.create!(title: "Salesforce Developer", category: "job", evidence: "Salesforce",
      requirements: "Obrigatório: Apex e SOQL", levels: ["Júnior"])
    Compatibility::Catalog::CACHE.clear
  end

  def confirm(*terms)
    terms.each { |name| ProfileSkill.confirm_from!(@profile, name, "manual") }
  end

  def analyze(resume = nil)
    Compatibility::Analysis.new(@job, Compatibility::Candidate.new(@profile, resume))
  end

  test "aliases and distinct technologies" do
    dictionary = Compatibility::Dictionary
    assert_equal dictionary.skills("LWC OOP Unit Testing REST API SFDC"), dictionary.skills("Lightning Web Components POO Testes unitários API REST Salesforce")
    assert_equal ["SQL", "JavaScript", "CRM", "Ruby on Rails"], dictionary.skills("SQL, JavaScript, CRM, Ruby on Rails, Flow, Oracle Apex")
    assert_equal ["Orientação a objetos"], dictionary.skills("Object-Oriented Programming")
  end

  test "A transfer never creates work experience or changes seniority" do
    @profile.experiences.create!(company: "Sintética", position: "Backend", technologies: "Ruby on Rails, JavaScript, SQL, testes automatizados")
    resume = @profile.resumes.build(version: 1, state: "needs_review", extracted_text: "Estudando Apex e LWC. Interesse em Marketing Cloud")
    @job.requirements = "Obrigatórios: Apex, SOQL, LWC, Apex Testing, Marketing Cloud"
    report = analyze(resume)
    assert_equal [:partial, :transfer, :partial, :transfer, :missing], report.technical.pluck(:state)
    assert_includes report.technical.first[:note], "Ruby on Rails"
    assert_empty report.matched
    assert_nil report.score.value
    assert_equal ["Júnior"], @profile.reload.seniorities
  end

  test "B confirmed evidence, sections, cache invalidation and high score" do
    confirm("Apex", "SOQL")
    @job.update!(requirements: "Required:\nApex, SOQL\nNice to have:\nLWC", description: "About us:\nWe love Java")
    first = Compatibility::Catalog.new(Compatibility::Candidate.new(@profile)).compare(@job)
    assert_equal [:required, :required, :optional], first.technical.pluck(:group)
    assert_equal ["Lightning Web Components"], first.gaps
    confirm("LWC")
    updated = Compatibility::Catalog.new(Compatibility::Candidate.new(@profile.reload)).compare(@job)
    assert_equal 100, updated.score.value
    assert_equal "Alta", updated.score.confidence
    @job.update!(requirements: "Mandatory: MuleSoft")
    assert_nil Compatibility::Catalog.new(Compatibility::Candidate.new(@profile)).compare(@job).score.value
  end

  test "C missing evidence is not a denial and no zero score is assigned" do
    confirm("SOQL")
    report = analyze
    assert_equal :missing, report.technical.first[:state]
    assert_equal :check, report.guidance.status
    assert_nil report.score.value
    assert_not report.blocked?
    @profile.summary = "Não tenho Apex"
    assert_equal :no, analyze.technical.first[:state]
    assert analyze.blocked?
  end

  test "D English preference is not fluency and explicit denial is visible" do
    @profile.preferences = { "Idiomas" => ["Inglês"] }
    @job.requirements = "Inglês fluente obrigatório"
    assert_equal :unknown, analyze.rows.first[:state]
    @profile.preferences["Inglês fluente"] = "Não"
    assert analyze.blocked?
    assert_equal @job.requirements, analyze.rows.first[:quote]
  end

  test "E weak description does not count a company technology as a requirement" do
    @job.requirements = nil
    @job.description = "Nossa empresa utiliza Apex e SQL."
    assert_empty analyze.technical
    assert_nil analyze.score.value
  end

  test "F educational relevance ignores missing topic and recommends only real current courses" do
    course = Opportunity.create!(title: "Bootcamp Salesforce Apex para iniciantes", category: "bootcamp",
      cost: "free", evidence: "Salesforce", description: "Aprenda Apex. Sem pré-requisitos.")
    course.dup.update!(deadline: Date.yesterday)
    catalog = Compatibility::Catalog.new(Compatibility::Candidate.new(@profile)).analyze(Opportunity.where(id: @job.id))
    assert_equal [course], catalog.recommendations
    assert_empty catalog.compare(course).gaps
    assert_nil catalog.compare(course).score
    assert_match(/Apex/, catalog.relevance(course))
  end

  test "G remote residence and work authorization are independent" do
    @profile.country = "Brasil"
    @job.work_mode = "Remoto"
    @job.requirements = "Must reside in the United States. Work authorization required."
    assert analyze.blocked?
    assert_equal :unknown, analyze.rows.find { |row| row[:name] == "Autorização de trabalho" }[:state]
    @profile.country = nil
    assert_not analyze.blocked?
  end

  test "course is not certification and official records are checked" do
    @job.requirements = "Required certification: Salesforce Administrator"
    cert = @profile.certifications.create!(name: "Salesforce Administrator", kind: "Curso concluído")
    assert_equal :unknown, analyze.rows.first[:state]
    cert.update!(kind: "Certificação profissional")
    assert_equal :met, analyze.rows.first[:state]
    cert.update!(expires_on: Date.yesterday)
    assert_equal :unknown, analyze.rows.first[:state]
  end

  test "known dimensions renormalize and stay within bounds" do
    rows = [{ group: :required, state: :met }, { group: :optional, state: :no }]
    assert_equal 75, Compatibility::Score.new(rows).value
    rows.first[:state] = :no
    assert_equal 0, Compatibility::Score.new(rows).value
    rows.first[:state] = :missing
    assert_nil Compatibility::Score.new(rows).value
  end

  test "reviewed denial, transfer and preferred headings retain distinct evidence" do
    @profile.summary = "Nome: Ruby. Não tenho SOQL. Interesse em Apex."
    confirm("SOQL", "JavaScript")
    @job.requirements = "Required Skills and Experience\nSOQL\nPreferred Skills and Experience\nLWC\nBenefits\nRuby"
    report = analyze
    assert_equal [:met, :transfer], report.technical.pluck(:state)
    assert_equal [:required, :optional], report.technical.pluck(:group)
    assert_not_includes Compatibility::Candidate.new(@profile).skills.keys, "Ruby"
  end

  test "cached report expires logically when answers or resume change" do
    @job.update!(requirements: "Fluent English required")
    old = Compatibility::Catalog.new(Compatibility::Candidate.new(@profile)).compare(@job)
    assert_not old.blocked?
    @profile.preferences["Inglês fluente"] = "Não"
    fresh = Compatibility::Catalog.new(Compatibility::Candidate.new(@profile)).compare(@job)
    assert fresh.blocked?
    assert_equal fresh.created_at, Compatibility::Catalog.new(Compatibility::Candidate.new(@profile)).compare(@job).created_at
  end

  test "explicit remote-only field differs from a location without an eligibility rule" do
    @profile.country = "Brasil"
    @job.work_mode = "Remoto"
    @job.location = "US only"
    assert analyze.blocked?
    @job.location = "US"
    assert_not analyze.blocked?
    assert_equal :unknown, analyze.rows.find { |r| r[:group] == :eligibility }[:state]
  end

  test "reviewed work statements differ from a term or a course" do
    resume = @profile.resumes.build(version: 1, state: "reviewed", reviewed_text: "Trabalhei com Apex. Curso de SOQL.")
    report = analyze(resume)
    assert_equal [:met, :partial], report.technical.pluck(:state)
    resume.state = "needs_review"
    resume.extracted_text = resume.reviewed_text
    assert_equal [:partial, :partial], analyze(resume).technical.pluck(:state)
  end

  test "a high score cannot override an explicit conflict or a deadline" do
    confirm("SOQL", "Apex")
    @profile.preferences["Inglês fluente"] = "Não"
    @job.requirements = "Required: Apex and SOQL. Fluent English required."
    assert_equal 100, analyze.score.value
    assert_equal :blocked, analyze.guidance.status
    @job.deadline = Date.yesterday
    assert_equal :closed, analyze.guidance.status
  end
end
