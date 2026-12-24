require "test_helper"

class SourceSettingsTest < ActionDispatch::IntegrationTest
  test "source settings reject arbitrary hosts, reserved keys and missing confirmation" do
    Source.configure!
    assert_no_difference "Source.count" do
      ["127.0.0.1", "https://evil.example", "../x", "x?url=y", "Manual", "CIANDT", "jobicy"].each do |key|
        post register_source_opportunities_path, params: { company: "Sintética", identifier: key, confirmed: "1" }
        assert_redirected_to settings_path(section: "sources")
      end
      post register_source_opportunities_path, params: { company: "Sintética", identifier: "synthetic" }
    end
    get settings_path(section: "sources")
    assert_select "form[action=?]", register_source_opportunities_path
    assert_select "nav a", count: 5
    assert_select "a", "Sottelli · Training Force"
    assert_select "a", "Jobicy"
    assert_empty SearchRun.all
  end

  test "explicit bulk search uses validated sources only and preserves disabled boards on seed" do
    Source.configure!
    Source.automated.update_all(enabled: false, retry_at: 1.hour.from_now)
    pending = Source.create!(key: "test-only", display_name: "Sintética")
    Source.configure!
    assert_empty Source.automated.where(enabled: true)
    post search_opportunities_path, params: { intent: "home", groups: ["jobs"], activate_all: "1" }
    assert_equal Source::BOARDS.size + Source::FEEDS.size, SearchRun.sole.source_search_runs.size
    assert_not pending.reload.enabled?
    assert_equal "failed", SearchRun.sole.state
  end
end
