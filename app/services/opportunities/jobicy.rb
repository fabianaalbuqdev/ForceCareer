module Opportunities
  class Jobicy < RemoteFeed
    HOST = "jobicy.com"
    PATH = "/api/jobs?count=100&tag=salesforce"
    PREFIX = "jobs/"

    def convert(row)
      { title: row.fetch("jobTitle"), description: row["jobDescription"] || row["jobExcerpt"],
        organization: row["companyName"], location: row["jobGeo"], announced_level: row["jobLevel"],
        published_on: date(row["pubDate"]), deadline: date(row["expiryDate"]) }
    end
  end
end
