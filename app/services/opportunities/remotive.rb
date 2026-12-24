module Opportunities
  class Remotive < RemoteFeed
    HOST = "remotive.com"
    PATH = "/api/remote-jobs?search=salesforce&limit=100"
    PREFIX = "remote-jobs/"

    def convert(row)
      { title: row.fetch("title"), description: row["description"], organization: row["company_name"],
        location: row["candidate_required_location"], published_on: date(row["publication_date"]) }
    end
  end
end
