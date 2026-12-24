module Opportunities
  class Search
    class Busy < StandardError; end

    def initialize(provider: nil)
      @provider = provider
    end

    def call(keys, filters)
      sources = Source.automated.where(enabled: true, key: keys).to_a
      raise Busy, "Ative e selecione uma fonte para buscar." if sources.empty?
      run = reserve(filters)
      sources.each do |source|
        run.touch
        collect(run, source)
      end
      errors = run.source_search_runs.where.not(error: nil).count
      state = errors.zero? ? "done" : (errors == sources.size ? "failed" : "partial")
      run.update!(state: state, finished_at: Time.current)
      run
    rescue StandardError
      run&.update!(state: "interrupted", finished_at: Time.current)
      raise
    end

    private

    def reserve(filters)
      SearchRun.where(state: "running", updated_at: ...2.minutes.ago).update_all(state: "interrupted", finished_at: Time.current)
      safe = filters.slice("levels", "category", "area", "work_mode", "contract", "language",
        "source", "state", "cost", "published", "found", "deadline", "saved", "fresh", "sort")
      SearchRun.create!(state: "running", filters: safe)
    rescue ActiveRecord::RecordNotUnique
      raise Busy, "Já existe uma busca em andamento."
    end

    def collect(run, source)
      report = run.source_search_runs.create!(source: source)
      if source.retry_at&.future?
        report.update!(error: "Aguarde até #{I18n.l(source.retry_at)} para consultar novamente.")
        return
      end
      source.update!(attempted_at: Time.current, retry_at: source.interval.from_now)
      provider = @provider || source.provider
      rows = provider.fetch(source.key)
      report.update!(received: rows.size, limitation: provider.limitation)
      matches = rows.filter_map { |row| Normalizer.call(row) }
      Source.transaction do
        matches.each do |row|
          _, result = Catalog.write!(source, row)
          report.increment(result)
        end
        report.update!(relevant: matches.size)
        source.update!(succeeded_at: Time.current, error: nil)
      end
    rescue Provider::Failure, Catalog::Conflict, ActiveRecord::ActiveRecordError, ArgumentError, TypeError, Nokogiri::XML::SyntaxError => e
      message = e.is_a?(Provider::Failure) ? e.message : "Dados inconsistentes. A atualização foi cancelada."
      retry_at = e.is_a?(Provider::Failure) ? e.retry_at : nil
      report.reload.update!(error: message)
      source.update!(error: message, retry_at: [source.retry_at, retry_at].compact.max)
    end
  end
end
