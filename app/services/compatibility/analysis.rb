module Compatibility
  class Analysis
    GROUPS = { required: "Técnica obrigatória", optional: "Técnica desejável", unspecified: "Importância não especificada",
      experience: "Experiência", education: "Formação e certificações", preferences: "Preferências", eligibility: "Participação" }.freeze
    STATES = { met: "Atendido", partial: "Evidência parcial", transfer: "Conhecimento transferível",
      missing: "Não identificado", no: "Não atendido", unknown: "A confirmar" }.freeze
    CONDITIONS = { experience: "Experiência", degree: "Formação", certificate: "Certificação",
      enrollment: "Matrícula ativa", authorization: "Autorização de trabalho", residence: "Residência exigida",
      territory: "Área de trabalho remoto", onsite: "Presença no local", english: "Inglês", spanish: "Espanhol" }.freeze
    attr_reader :guidance, :duration, :rows, :score, :topics, :interests, :created_at

    def initialize(item, candidate)
      @created_at = Time.current
      @rows = []
      @learning = Opportunity::EDUCATION.key?(item.category)
      requirements = Requirements.new(item)
      @topics = requirements.topics
      @interests = topics & candidate.goals
      requirements.technical.each do |name, (group, quote)|
        state, note, related = candidate.match(name)
        add(group, name, state, quote, note, technical: true, related: related)
      end
      requirements.conditions.each do |key, (rank, quote)|
        state, note = condition(key, Dictionary.fold(quote), candidate)
        group = case key
        when :experience then :experience
        when :degree, :certificate then :education
        else :eligibility
        end
        add(group, CONDITIONS.fetch(key), state, quote, note, priority: rank)
      end
      preferences(item, candidate.preferences)
      @duration = requirements.duration
      unless @learning
        @score = Score.new(rows)
        @guidance = Guidance.new(item, self, requirements.incidental)
      end
    end

    def learning? = @learning
    def technical = rows.select { |row| row[:technical] }
    def matched = technical.select { |r| r[:state] == :met }.pluck(:name)
    def gaps = technical.reject { |r| r[:state] == :met }.pluck(:name)
    def attention = rows.reject { |r| r[:state] == :met }
    def blocked? = rows.any? { |r| r[:state] == :no && r[:priority] == :required }

    private

    def add(group, name, state, quote, note, technical: false, priority: group, related: false)
      @rows << { related: related, group: group, name: name, state: state, quote: quote, note: note, technical: technical, priority: priority }
    end

    def condition(key, text, person)
      case key
      when :english, :spanish, :enrollment, :onsite
        question = { english: "Inglês fluente", spanish: "Espanhol fluente", enrollment: "Matrícula ativa",
          onsite: "Disponibilidade presencial" }.fetch(key)
        answer = person.preferences[question]
        if answer && (![:english, :spanish].include?(key) || text.match?(/\b(fluent\w*|fluencia|fluency)\b/))
          return [answer == "Sim" ? :met : :no, "#{question} · #{answer} (declaração no perfil)"]
        end
      when :residence
        country = region(Dictionary.fold(person.country))
        required = region(text.gsub(/\b(?:join|with|for|contact) us\b/, ""))
        if country && required && !text.match?(/\b(or|ou|except|exceto|relocate)\b/)
          return [:no, "O país informado no perfil difere do exigido. Confira a restrição na origem."] if country != required
          return [:met, "País de residência informado no perfil."] if text.match?(/\A(?:remote )?(?:us|usa|brasil|brazil|canada|portugal|france|franca) only\z/)
          return [:partial, "O país coincide. Confira a área exata."]
        end
      when :experience
        names = Dictionary.skills(text)
        if names.any? && person.experience.any? { |job| (names - Dictionary.skills(job)).empty? && !job.match?(/\b(sem|nao|no experience)\b/) }
          return [text.match?(/\b(anos?|years?|months?|meses|yrs?)\b/) ? :partial : :met, "Experiência cadastrada com #{names.join(', ')}. Duração não calculada."]
        end
      when :certificate
        found = person.certificates.find { |name| name.size >= 8 && text.include?(name) }
        return [:met, "Certificação profissional cadastrada, sem validação externa."] if found
      when :degree
        completed = person.education.any? { |record| record.match?(/\b(concluido|concluida|completed)\b/) && record.match?(/\b(superior|graduacao|bacharelado|bachelor)\b/) }
        return [:met, "Formação superior concluída no perfil."] if completed && text.match?(/\A(?:ensino superior completo|graduacao completa)(?: obrigatori[oa])?\z/)
        return [:partial, "Formação cadastrada. Confira área e conclusão."] if person.education.any?
      end
      [:unknown, "Confira a condição na fonte."]
    end

    def region(text)
      countries = { brasil: /\b(brasil|brazil|br)\b/, usa: /\b(eua|usa|us|united states|estados unidos)\b/,
        portugal: /\bportugal\b/, canada: /\bcanada\b/, france: /\b(franca|france)\b/ }
      matches = countries.select { |_, regex| text.match?(regex) }.keys
      matches.first if matches.one?
    end

    def preferences(item, prefs)
      { "Níveis" => item.levels, "Modalidade" => item.work_mode, "Contratação" => item.contract,
        "Idiomas" => item.language, "País" => item.country, "Cidade" => item.location }.each do |key, actual|
        wanted = Array(prefs[key]).compact_blank
        next if wanted.empty?
        next if %w[País Cidade].include?(key) && Array(prefs["Mobilidade"]).include?("Tenho interesse em oportunidades internacionais")
        values = Array(actual).compact_blank
        result = if values.empty?
          :unknown
        elsif wanted.any? { |v| values.any? { |x| Dictionary.fold(x) == Dictionary.fold(v) } }
          :met
        elsif key == "Cidade"
          :unknown
        else
          :no
        end
        add(:preferences, key, result, values.join(", ").presence || "Não informado", "Preferência · #{wanted.join(', ')}")
      end
    end
  end
end
