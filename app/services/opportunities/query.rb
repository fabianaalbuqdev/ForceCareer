module Opportunities
  class Query
    SORTS = { "recent" => "Mais recentes", "oldest" => "Mais antigas", "updated" => "Última atualização",
      "deadline" => "Prazo de inscrição", "title" => "Título A–Z" }.freeze
    MULTI = %w[levels area work_mode contract language category].freeze
    SINGLE = %w[q organization location country source state cost published found deadline sort saved fresh].freeze
    OBJECTIVES = Profile::CHOICES["Objetivos"].zip(%w[job internship trainee bootcamp course project event certification voucher]).to_h.freeze

    def self.defaults(profile)
      preferences = profile.preferences
      goals = Array(preferences["Objetivos"])
      international = Array(preferences["Mobilidade"]).include?("Tenho interesse em oportunidades internacionais")
      { "levels" => profile.seniorities, "area" => profile.specialties.pluck(:name),
        "work_mode" => preferences["Modalidade"], "contract" => preferences["Contratação"],
        "language" => preferences["Idiomas"], "category" => goals.filter_map { |g| OBJECTIVES[g] },
        "cost" => ("free" if goals == ["Cursos gratuitos"]),
        "country" => (preferences["País"] unless international),
        "location" => (preferences["Cidade"].presence || preferences["Estado"] unless international) }.compact_blank
    end

    def initialize(filters)
      @filters = filters
    end

    def call(scope = Opportunity.all)
      f = @filters
      items = scope.by_state(f["state"])
      items = items.where(saved: true) if f["saved"] == "1"
      items = items.where(viewed_at: nil) if f["fresh"] == "1"
      %w[category work_mode contract language cost].each do |key|
        items = items.where(key => Array(f[key]).map { |v| v == "?" ? nil : v }) if f[key].present?
      end
      if f["levels"].present?
        levels = f["levels"]
        items = items.where("EXISTS (SELECT 1 FROM json_each(opportunities.levels) WHERE value IN (?)) OR (? = 1 AND json_array_length(levels) = 0)", levels, levels.include?("?") ? 1 : 0)
      end
      if f["area"].present?
        items = items.where(id: OpportunitySpecialty.joins(:specialty).where(specialties: { name: f["area"] }).select(:opportunity_id))
      end
      if f["source"].present?
        items = items.where(id: OpportunitySource.joins(:source).where(sources: { key: f["source"] }).select(:opportunity_id))
      end
      { "q" => %w[title description requirements organization technologies], "organization" => %w[organization],
        "country" => %w[country], "location" => %w[location] }.each do |key, columns|
        next if f[key].blank?
        term = key == "country" ? Normalizer.country(f[key]) : f[key]
        sql = columns.map { |col| "#{col} LIKE :term ESCAPE '!'" }.join(" OR ")
        items = items.where(sql, term: "%#{Opportunity.sanitize_sql_like(term, '!')}%")
      end
      { "published" => :published_on, "found" => :created_at, "deadline" => :deadline }.each do |key, field|
        next if f[key].blank?
        date = Date.iso8601(f[key]) rescue nil
        next unless date
        items = items.where(field => key == "deadline" ? (..date) : (date..))
      end
      case f["sort"]
      when "oldest" then items.order(:created_at, :id)
      when "updated" then items.order(updated_at: :desc, id: :desc)
      when "title" then items.order(:title, :id)
      when "deadline" then items.order(Arel.sql("deadline IS NULL"), :deadline, :id)
      else items.order(created_at: :desc, id: :desc)
      end
    end
  end
end
