module Compatibility
  class Guidance
    LABELS = {
      prioritize: "Vale priorizar a candidatura", check: "Confira antes de se candidatar",
      low: "Baixa prioridade para sua busca", blocked: "Há um requisito obrigatório não atendido",
      closed: "Oportunidade encerrada", archived: "Oportunidade arquivada"
    }.freeze
    attr_reader :status, :reason

    def initialize(item, report, incidental)
      @status, @reason = decide(item, report, incidental)
    end

    def label = LABELS.fetch(status)
    def prioritize? = status == :prioritize

    private

    def decide(item, report, incidental)
      return [:closed, "O prazo venceu ou a fonte informou o encerramento."] if %w[closed expired].include?(item.availability)
      return [:archived, "Você arquivou esta vaga."] if item.archived_at
      required = report.attention.select { |row| row[:priority] == :required }
      failed = required.select { |row| row[:state] == :no }
      return [:blocked, "Seu perfil indica uma incompatibilidade em #{names(failed)}. Confira a exigência na fonte."] if failed.any?
      if incidental
        return [:low, "Salesforce aparece apenas como exemplo de plataforma. A vaga tem outro foco."]
      end
      if required.any?
        return [:check, "Falta confirmar se você atende a estes requisitos obrigatórios: #{names(required)}."]
      end
      mismatch = report.attention.select { |row| row[:group] == :preferences && row[:state] == :no }
      return [:low, "A vaga difere das suas preferências de #{names(mismatch).downcase}."] if mismatch.any?
      conditions = report.attention.select { |row| row[:group] == :eligibility && row[:priority] != :optional }
      return [:check, "Confirme as condições de participação: #{names(conditions)}."] if conditions.any?
      if report.score.value && report.score.value >= 70 && report.matched.any?
        return [:prioritize, "Seu perfil confirma #{report.matched.first(3).to_sentence}. Confira os demais critérios na fonte."]
      end
      return [:low, "A correspondência entre os critérios avaliados e seu perfil é limitada."] if report.score.value && report.score.value < 50
      return [:check, "Confira se sua experiência cobre #{report.gaps.first(3).to_sentence}."] if report.gaps.any?
      return [:check, "O anúncio traz poucos requisitos claros para recomendar a candidatura."] if report.technical.empty?
      [:check, "Há conhecimentos em comum. Revise a experiência e as condições pedidas no anúncio."]
    end

    def names(rows)
      rows.pluck(:name).first(3).to_sentence
    end
  end
end
