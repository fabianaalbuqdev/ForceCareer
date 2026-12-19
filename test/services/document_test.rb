require "test_helper"
require_relative "../document_samples"

class DocumentTest < ActiveSupport::TestCase
  include DocumentSamples

  test "excerpts preserve source wording without inferring levels" do
    result = Resumes::InformationParser.call("Experiência profissional\nEmpresa fictícia · Sênior\nFormação acadêmica\nCurso fictício\nCertificações\nTeste fictício")
    assert_equal "Empresa fictícia · Sênior", result.dig("excerpts", "Experiências")
    assert_equal "Curso fictício", result.dig("excerpts", "Formação acadêmica")
    assert_equal "Teste fictício", result.dig("excerpts", "Certificações e conquistas")
    assert_not result.key?("seniorities")
  end

  test "bounded document readers" do
    assert_equal "Apex", Resumes::Document.read(pdf, "pdf")
    assert_includes Resumes::Document.read(docx, "docx"), "Pessoa Fictícia"
    assert_equal "", Resumes::Document.read(docx(""), "docx")
    ["word/vbaProject.bin", "../bad", "word/embeddings/test"].each do |entry|
      assert_raises(Resumes::Document::Invalid) { Resumes::Document.read(docx(extra: entry), "docx") }
    end
    assert_raises(Resumes::Document::Invalid) { Resumes::Document.read(docx("x" * 200_000), "docx") }
  end

  test "size and MIME limits" do
    file = ActionDispatch::Http::UploadedFile.new(tempfile: StringIO.new("x" * (Resumes::TextExtractor::LIMIT + 1)), filename: "test.pdf", type: "application/pdf")
    assert_raises(Resumes::TextExtractor::Invalid) { Resumes::TextExtractor.upload(file) }
    file.content_type = "application/octet-stream"
    assert_raises(Resumes::TextExtractor::Invalid) { Resumes::TextExtractor.upload(file) }
  end

  test "manual choices, dates and skill normalization" do
    profile = Profile.create!(id: 1)
    assert_not profile.update(seniorities: ["Automático"])
    assert_not profile.experiences.build(company: "Teste", position: "Teste", current: true, ended_on: Date.today).valid?
    assert_not profile.educations.build(course: "Teste", institution: "Teste", started_on: Date.today, ended_on: Date.yesterday).valid?
    assert_not profile.certifications.build(name: "Teste", kind: "Badge", issued_on: Date.today, expires_on: Date.yesterday).valid?
    Skill.create!(name: " LWC ")
    assert_not Skill.new(name: "Lightning Web Components").valid?
  end
end
