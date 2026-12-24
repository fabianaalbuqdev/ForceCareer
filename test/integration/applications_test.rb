require "test_helper"
require_relative "../document_samples"

class ApplicationsTest < ActionDispatch::IntegrationTest
  include DocumentSamples

  setup do
    Source.configure!
    @profile = Profile.create!(id: 1, full_name: "Pessoa Sintética", goal: "Salesforce")
    @blobs = []
  end
  teardown { @blobs.each { |blob| blob.service.delete(blob.key) } }

  def opportunity(**options)
    item = Opportunity.create!(**{ title: "Salesforce fictício", category: "job", evidence: "Salesforce" }.merge(options))
    item.opportunity_sources.create!(source: Source.find_by!(key: "manual"),
      url: "https://example.org/vagas/#{item.id}", last_seen_at: Time.current)
    item
  end

  def prepare(*items, resume: nil)
    post applications_path, params: { ids: items.map(&:id), resume_id: resume&.id }
    follow_redirect!
    assert_response :success
    JobApplication.last
  end

  def checks
    css_select('input[name^="entry[checks]"]').to_h { |box| [box["name"][/\d+/], box["value"]] }
  end

  def approve(values = checks, confirm: 1)
    post review_applications_path, params: { entry: { confirm: confirm, checks: values } }
    assert_response :redirect
  end

  def update_entry(row, operation, **data)
    patch application_path(row), params: { operation: operation, entry: { revision: row.reload.lock_version }.merge(data) }
    assert_response :redirect
    row.reload
  end

  test "ten choices reuse a single document and changing one invalidates its review" do
    2.times do |i|
      post profile_resumes_path, params: { document: upload(pdf("Apex #{i}")) }
      @blobs << Resume.last.document.blob
    end
    items = Array.new(10) { opportunity }
    get opportunities_path
    assert_select "input[form=batch-form]", count: 10
    row = prepare(*items, resume: Resume.first)
    assert_equal 10, checks.size
    assert_equal [Resume.first.id], JobApplication.distinct.pluck(:resume_id)
    assert_equal 2, ActiveStorage::Blob.count
    approve
    assert_equal 10, JobApplication.where(status: "ready").count
    update_entry(row, "edit", resume_id: Resume.last.id)
    assert_equal "preparing", row.status
    assert_nil row.reviewed_at
    assert_equal 9, JobApplication.where(status: "ready").count
  end

  test "manual local workflow rejects duplicates, stale reviews and unconfirmed submissions" do
    item = opportunity
    row = prepare(item)
    assert_includes response.body, "Pessoa Sintética"
    assert_includes response.body, "Manual assistida"
    values = checks
    approve(values, confirm: 0)
    assert_equal "preparing", row.reload.status
    item.update!(organization: "Teste")
    approve(values)
    assert_equal "preparing", row.reload.status
    assert_no_difference "JobApplication.count" do
      prepare(item)
      assert_includes response.body, "Já registradas: 1"
    end
    approve
    assert_equal "ready", row.reload.status
    update_entry(row, "change", status: "submitted")
    assert_nil row.submitted_at
    update_entry(row, "change", status: "unknown")
    update_entry(row, "change", status: "preparing", confirm: 1)
    assert_equal "unknown", row.status
    update_entry(row, "change", status: "submitted", confirm: 1)
    assert row.submitted_at
    update_entry(row, "change", status: "hr", confirm: 1)
    update_entry(row, "note", note: "<script>teste</script>", next_step: "Conversa")
    get application_path(row)
    assert_includes response.body, "&lt;script&gt;"
    assert_equal "hr", row.status
    assert_equal 6, row.application_events.count
  end

  test "partial preparation, pending requirements, custom question and reusable text" do
    row = prepare(opportunity(closed: true), opportunity(requirements: "Telefone obrigatório"))
    assert_includes response.body, "Indisponível ·"
    assert_equal 1, JobApplication.count
    assert_empty checks
    @profile.update!(phone: "00000000")
    update_entry(row, "edit", question: "Disponibilidade?", required_answer: 1)
    get application_path(row)
    assert_includes response.body, "Resposta da empresa"
    assert_empty checks
    update_entry(row, "edit", answer: "Teste")
    get application_path(row)
    approve
    assert_equal "ready", row.reload.status
    patch answers_applications_path, params: { entry: { label: "Apresentação pessoal", body: "Teste local", confirm: 1 } }
    follow_redirect!
    assert_includes response.body, "Teste local"
    assert_equal 1, checks.size
    update_entry(row, "change", status: "submitted", confirm: 1)
    assert_nil row.submitted_at
    update_entry(row, "change", status: "cancelled")
    assert_equal "cancelled", row.status
  end

  test "exact selection, repeated clicks and safe recovery from confirmed failure" do
    first, second = opportunity, opportunity
    prepare(first, second)
    row = JobApplication.first
    approve(checks.slice(row.id.to_s))
    assert_equal %w[ready preparing], JobApplication.order(:id).pluck(:status)
    old_revision = row.reload.lock_version
    update_entry(row, "change", status: "failed", note: "Limite de requisições")
    update_entry(row, "change", status: "submitted", confirm: 1, revision: old_revision)
    assert_nil row.submitted_at
    update_entry(row, "change", status: "preparing")
    assert_equal "failed", row.status
    update_entry(row, "change", status: "preparing", confirm: 1)
    assert_equal "preparing", row.status
    assert_nil row.review_digest
    assert_no_difference "JobApplication.count" do
      prepare(first, second)
      assert_includes response.body, "Já registrada ·"
    end
  end

  test "a shared portal homepage allows separate jobs but a shared vacancy URL does not" do
    jobs = Array.new(2) { opportunity }
    jobs.each { |item| item.opportunity_sources.first.update!(apply_url: "https://example.org/") }
    prepare(*jobs)
    assert_equal 2, JobApplication.count
    copy = opportunity
    copy.opportunity_sources.first.update!(source: Source.find_by!(key: "ciandt"), url: jobs.first.opportunity_sources.first.url + "?utm_source=test")
    assert_no_difference("JobApplication.count") { prepare(copy) }
  end

  test "remote requests cannot read local applications or answers" do
    get applications_path, env: { "REMOTE_ADDR" => "192.0.2.23" }
    assert_response :forbidden
    assert_not_includes response.body, @profile.full_name
  end

  test "education has distinct states and automation is unavailable" do
    row = prepare(opportunity(category: "bootcamp", cost: "free"))
    assert_includes response.body, "Inscrição"
    update_entry(row, "edit", mode: "automatic")
    assert_equal "assisted", row.mode
    update_entry(row, "edit", mode: "manual")
    get application_path(row)
    approve
    update_entry(row, "change", status: "submitted", confirm: 1)
    update_entry(row, "change", status: "offer")
    assert_equal "submitted", row.status
    update_entry(row, "change", status: "enrolled")
    assert_equal "Inscrição confirmada", row.label
  end
end
