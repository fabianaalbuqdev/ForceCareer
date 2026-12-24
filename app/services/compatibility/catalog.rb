module Compatibility
  class Catalog
    VERSION = "1.1"
    CACHE = ActiveSupport::Cache::MemoryStore.new(size: 16.megabytes, expires_in: 30.minutes)
    attr_reader :visible_reports, :results, :frequency, :recommendations, :candidate

    def initialize(candidate)
      @candidate = candidate
      @results = {}
      @courses = {}
    end

    def compare(item)
      @results[item.id] ||= CACHE.fetch([VERSION, Date.current, candidate.signature, item.cache_key_with_version]) do
        Analysis.new(item, candidate)
      end
    end

    def analyze(scope)
      scope.reorder(nil).find_each(batch_size: 100) { |item| compare(item) }
      @visible_reports = results.values
      jobs = visible_reports.reject(&:learning?)
      @frequency = jobs.flat_map { |job| job.technical.pluck(:name) }.tally
      @needs = jobs.flat_map(&:gaps).tally
      Opportunity.learning.visible.where(closed: false).where("deadline IS NULL OR deadline >= ?", Date.current).find_each do |item|
        @courses[item.id] = item
        compare(item)
      end
      @recommendations = recommend(@needs.keys)
      self
    end

    def recommend(names)
      @courses.values.select { |course| results.fetch(course.id).topics.intersect?(names) }
        .sort_by { |course| [*education_order(course), -course.created_at.to_i] }.first(5)
    end

    def relevance(item)
      analysis = results.fetch(item.id)
      relevant = analysis.topics & @frequency.keys
      return "Desenvolve #{relevant.first(3).join(', ')}" if relevant.any?
      return "Interesse em #{analysis.interests.join(', ')}" if analysis.interests.any?
      "Relação com seus objetivos a confirmar"
    end

    def rank(items, order)
      items.sort_by do |item|
        report = results.fetch(item.id)
        expired = %w[closed archived expired].include?(item.availability)
        key = if order == "education"
          [report.learning? ? 0 : 1, *education_order(item)]
        else
          confidence = { "Alta" => 0, "Moderada" => 1 }.fetch(report.score&.confidence, 2)
          priority = { prioritize: 0, check: 1, low: 2 }.fetch(report.guidance&.status, 3)
          [report.learning? ? 1 : 0, priority, -(report.score&.value || -1), confidence, -report.matched.size]
        end
        [expired ? 1 : 0, report.blocked? ? 1 : 0, *key, item.availability == "available" ? 0 : 1,
          -(item.published_on || item.created_at.to_date).jd, -item.id]
      end
    end

    private

    def education_order(item)
      report = results.fetch(item.id)
      related = report.topics.sum { |name| @needs.fetch(name, 0) }
      preferences = report.rows.count { |r| r[:group] == :preferences && r[:state] == :met }
      [report.blocked? ? 1 : 0, -related, -report.interests.size, item.cost == "free" ? 0 : 1, -preferences]
    end
  end
end
