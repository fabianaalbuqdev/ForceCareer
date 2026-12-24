require "test_helper"

class ExpandedSourcesTest < ActiveSupport::TestCase
  setup { Source.configure! }

  test "two bounded Lever pages and verified custom board" do
    source = Source.new(key: "synthetic-01", display_name: "Empresa Sintética")
    adapter = source.provider
    paths = []
    adapter.define_singleton_method(:get) do |path|
      paths << path
      Array.new(100) do |i|
        id = "#{paths.size}-#{i}"
        { id: id, text: "SFDC QA", hostedUrl: "https://jobs.lever.co/synthetic-01/#{id}" }
      end.to_json
    end
    source.define_singleton_method(:provider) { adapter }
    source.verify_board!
    assert source.verified_board?
    assert_not source.enabled?
    assert_equal 2, paths.size
    assert_match(/skip=100$/, paths.last)
    assert adapter.limitation
    assert_raises(Opportunities::Provider::Failure) { source.verify_board! }
    assert_raises(Opportunities::Provider::Failure) { adapter.fetch("../admin") }
    assert_equal 2, paths.size
  end

  test "public feeds use fixed paths, attribute results and respect delays" do
    source = Source.find_by!(key: "jobicy")
    source.update!(enabled: true)
    provider = source.provider
    row = { id: 321, jobTitle: "SFDC Field Service", jobLevel: "Entry Level",
      url: "https://jobicy.com/jobs/321-example", companyName: "Empresa sintética", jobGeo: "Worldwide",
      pubDate: "2026-01-01", expiryDate: "2026-02-01", jobDescription: "<script>bad()</script>Salesforce Flow" }
    provider.define_singleton_method(:get) { |path| raise unless path == Opportunities::Jobicy::PATH; { jobs: [row] }.to_json }
    search = Opportunities::Search.new(provider: provider)
    run = search.call(["jobicy"], {})
    assert_equal "done", run.state
    item = Opportunity.sole
    assert_equal ["Júnior"], item.levels
    assert_equal "expired", item.availability
    assert_equal "Salesforce Flow", item.description
    assert_includes item.specialties.pluck(:name), "Salesforce Field Service"
    assert_match(/global/, item.remote_scope)
    assert_equal "failed", search.call(["jobicy"], {}).state
    row[:url] = "https://jobicy.com.evil.example/jobs/1"
    assert_raises(Opportunities::Provider::Failure) { provider.fetch("jobicy") }
    remote = Source.find_by!(key: "remotive")
    assert_equal 6.hours, remote.interval
    client = remote.provider
    client.define_singleton_method(:get) do |_|
      { jobs: [{ id: 42, title: "Salesforce Architect", url: "https://remotive.com/remote-jobs/dev/42",
        candidate_required_location: "USA", publication_date: "2026-03-01" }] }.to_json
    end
    normalized = Opportunities::Normalizer.call(client.fetch("remotive").sole)
    assert_empty normalized[:levels]
    assert_nil normalized[:country]
    assert_equal "USA", normalized[:location]
    assert_equal "Remoto", normalized[:work_mode]
  end

  test "malformed feeds and timeouts are controlled" do
    adapter = Opportunities::Jobicy.new
    ["{}", "[]", "{", '{"jobs":[{}]}', '{"success":false,"jobs":[]}'].each do |body|
      adapter.define_singleton_method(:get) { |_| body }
      assert_raises(Opportunities::Provider::Failure) { adapter.fetch("jobicy") }
    end
    adapter.define_singleton_method(:get) { |_| raise Timeout::Error }
    assert_raises(Opportunities::Provider::Failure) { adapter.fetch("jobicy") }
  end

  test "matching long description across platforms preserves favorites and provenance" do
    data = Opportunities::Normalizer.call({ external_id: "123", title: "Salesforce Developer",
      location: "Brasil", organization: "Empresa sintética", description: "Desenvolver soluções Salesforce. " * 9,
      url: "https://example.org/jobs/123" })
    source = Source.find_by!(key: "ciandt")
    remote = Source.find_by!(key: "jobicy")
    item, = Opportunities::Catalog.write!(source, data)
    item.update!(saved: true)
    second = data.merge(url: "https://jobicy.com/jobs/789-synthetic", external_id: "789")
    2.times { Opportunities::Catalog.write!(remote, second) }
    assert item.reload.saved?
    assert_equal 2, item.sources.count
    assert_equal 1, Opportunity.count
    Opportunities::Catalog.write!(remote, second.merge(url: "https://jobicy.com/jobs/790-other", external_id: "790"))
    assert_equal 2, Opportunity.count
  end

  test "ambiguous terms and advertised seniority" do
    ["Oracle Apex", "CRM", "Cloud", "Flow", "Force", "ERP"].each do |title|
      assert_nil Opportunities::Normalizer.call({ title: title, description: "Salesforce or another CRM" })
    end
    { "Lead" => [], "Associate" => [], "Architect" => [], "Mid-level" => ["Pleno"],
      "Graduate Program" => ["Trainee"], "Sr." => ["Sênior"] }.each do |role, levels|
      assert_equal levels, Opportunities::Normalizer.call({ title: "SFDC #{role}" })[:levels]
    end
    assert_equal "bootcamp", Opportunities::Normalizer.call({ title: "Bootcamp Salesforce" })[:category]
    assert_equal "pool", Opportunities::Normalizer.call({ title: "Salesforce talent pool" })[:category]
    assert_includes Opportunities::Normalizer.call({ title: "Saleforce DevOps" })[:areas], "Salesforce DevOps"
  end
end
