require "test_helper"

class OpportunityTest < ActiveSupport::TestCase
  class FakeLever < Opportunities::Lever
    attr_accessor :response
    def request(key)
      raise response if response.is_a?(Exception)
      response
    end
  end

  setup do
    Source.configure!
    @source = Source.find_by!(key: "ciandt")
    @source.update!(enabled: true)
    @adapter = FakeLever.new
    @raw = { id: "synthetic-1", text: "Junior Salesforce Developer", country: "BR",
      workplaceType: "remote", hostedUrl: "https://jobs.lever.co/ciandt/synthetic-1",
      descriptionPlain: "<script>alert(1)</script><p>SOQL</p>" }
    @adapter.response = [@raw].to_json
    @search = Opportunities::Search.new(provider: @adapter)
  end

  test "Salesforce relevance requires context and explicit level" do
    ["Apex", "Flow", "LWC", "JavaScript", "Comercial CRM", "CRM/Salesforce", "Experience with large implementations (ERP/SAP, CRM/Salesforce, MDM or data platforms)"].each do |text|
      assert_nil Opportunities::Normalizer.call({ title: "Analista", description: text })
    end
    row = Opportunities::Normalizer.call({ title: "Salesforce", work_mode: "hybrid" })
    assert_empty row[:levels]
    assert_equal "Híbrido", row[:work_mode]
    assert_nil row[:country]
    assert_equal "internship", Opportunities::Normalizer.call({ title: "Salesforce Internship" })[:category]
    assert_equal "course", Opportunities::Normalizer.call({ title: "Curso Salesforce para iniciantes", category: "course" }, manual: true)[:category]
  end

  test "valid response normalized and repeated updates preserve organization" do
    run = @search.call(["ciandt"], { "q" => "synthetic private", "levels" => ["Júnior"] })
    assert_equal "done", run.state
    assert_nil run.filters["q"]
    assert_equal 1, run.source_search_runs.sole.added
    item = Opportunity.sole
    assert_equal "Brasil", item.country
    assert_equal "Remoto", item.work_mode
    assert_equal ["Júnior"], item.levels
    assert_equal "SOQL", item.description
    assert_includes item.specialties.pluck(:name), "Salesforce Developer"
    item.update!(saved: true, archived_at: Time.current, viewed_at: Time.current)
    @source.reload.update!(retry_at: nil)
    assert_equal 1, @search.call(["ciandt"], {}).source_search_runs.sole.duplicates
    @source.reload.update!(retry_at: nil)
    @adapter.response = [@raw.merge(text: "Salesforce Developer Jr")].to_json
    assert_equal 1, @search.call(["ciandt"], {}).source_search_runs.sole.updated_count
    assert_equal "archived", item.reload.availability
    assert item.saved
    assert item.viewed_at
    assert_equal 1, Opportunity.count
    assert_raises(ActiveRecord::RecordNotUnique) { item.opportunity_sources.sole.dup.save! }
  end

  test "identical titles from distinct postings remain separate and origin references survive" do
    data = Opportunities::Normalizer.call({ title: "Salesforce QA", url: "https://example.org/jobs/1", external_id: "1" })
    item, = Opportunities::Catalog.write!(@source, data)
    Opportunities::Catalog.write!(Source.find_by!(key: "swile"), data.merge(url: data[:url] + "?utm_source=test"))
    assert_equal 2, item.opportunity_sources.count
    Opportunities::Catalog.write!(@source, data.merge(external_id: "2", url: "https://example.org/jobs/2"))
    assert_equal 2, Opportunity.count
  end

  test "errors isolated, throttle, empty and malformed data do not erase records" do
    Source.automated.update_all(enabled: true)
    assert_equal "partial", @search.call(Source::BOARDS.keys, {}).state
    item = Opportunity.sole
    assert_equal "failed", @search.call(["ciandt"], {}).state
    [Timeout::Error.new, "invalid", "{}", "[{}]", '[{"id":1}]'].each do |value|
      @source.reload.update!(retry_at: nil)
      @adapter.response = value
      assert_equal "failed", @search.call(["ciandt"], {}).state
      assert_equal "available", item.reload.availability
    end
    @source.reload.update!(retry_at: nil)
    @adapter.response = "[]"
    assert_equal "done", @search.call(["ciandt"], {}).state
    item.update!(verified_at: 8.days.ago)
    assert_equal "unknown", item.availability
    item.update!(deadline: Date.yesterday)
    assert_equal "expired", item.availability
    assert_includes Opportunity.by_state("expired"), item
    SearchRun.create!(state: "running")
    assert_raises(Opportunities::Search::Busy) { @search.call(["ciandt"], {}) }
  end

  test "HTTP failures, redirects, limits and restricted destinations" do
    [301, 401, 403, 404, 429, 500, 503].each do |code|
      response = Net::HTTPResponse.new("1.1", code.to_s, "synthetic")
      response["Retry-After"] = "120"
      error = assert_raises(Opportunities::Lever::Failure) { @adapter.read_response(response) }
      assert_operator error.retry_at, :>, 1.minute.from_now
    end
    response = Net::HTTPResponse.new("1.1", "200", "OK")
    response["Content-Type"] = "application/json"
    def response.read_body
      yield "x" * (Opportunities::Lever::MAX_BYTES + 1)
    end
    assert_raises(Opportunities::Lever::Failure) { @adapter.read_response(response) }
    assert_raises(Opportunities::Lever::Failure) { @adapter.fetch("not-configured") }
    %w[127.0.0.1 10.0.0.1 192.168.0.1 169.254.169.254 ::1 ::ffff:127.0.0.1].each do |ip|
      assert_not Opportunities::Links.public_ipv4?(ip)
    end
    %w[http://example.org/ javascript:alert(1) https://localhost/ https://user@example.org/ https://127.0.0.1/ https://example.org/?token=bad].each do |url|
      assert_nil Opportunities::Links.key(url)
    end
  end
end
