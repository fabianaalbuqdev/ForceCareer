module Compatibility
  class Score
    WEIGHTS = { required: 45, optional: 15, experience: 15, education: 10, preferences: 15 }.freeze
    POINTS = { met: 1.0, partial: 0.5, transfer: 0.25, no: 0.0 }.freeze
    attr_reader :value, :confidence, :breakdown, :reason

    def initialize(rows)
      @breakdown = {}
      scored = rows.select { |row| WEIGHTS.key?(row[:group]) }
      known = scored.select { |row| POINTS.key?(row[:state]) }
      core = known.reject { |row| row[:group] == :preferences }
      coverage = known.size.fdiv([scored.size, 1].max)
      scored.group_by { |row| row[:group] }.each do |group, criteria|
        values = criteria.filter_map { |row| POINTS[row[:state]] }
        next if values.empty?
        @breakdown[group] = values.sum / values.size
      end
      @confidence = "Baixa"
      @reason = if core.size < 2
        "Menos de dois critérios técnicos ou profissionais avaliáveis."
      elsif scored.any? { |row| row[:group] == :required && row[:state] == :missing }
        "Há competências obrigatórias sem evidência."
      elsif coverage < 0.6
        "Há evidência para menos de 60% dos critérios com peso."
      elsif core.none? { |row| [:met, :no].include?(row[:state]) }
        "As evidências disponíveis são apenas parciais ou transferíveis."
      end
      return if reason
      total = breakdown.keys.sum { |group| WEIGHTS.fetch(group) }
      @value = (100 * breakdown.sum { |group, ratio| WEIGHTS.fetch(group) * ratio } / total).round.clamp(0, 100)
      @confidence = coverage >= 0.85 && core.size >= 3 && core.all? { |row| [:met, :no].include?(row[:state]) } ? "Alta" : "Moderada"
    end

    def label
      case value
      when nil then "Análise inconclusiva"
      when 85.. then "Muito alta"
      when 70.. then "Alta"
      when 50.. then "Moderada"
      else "Limitada"
      end
    end
  end
end
