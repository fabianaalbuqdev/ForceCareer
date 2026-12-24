module Compatibility
  class Requirements
    REQUIRED = /\b(obrigatori\w*|necessari\w*|requisitos?|imprescindivel|exigid\w*|required|requirements?|must|mandatory|pre requisitos?|prerequisites?|exige)\b/
    OPTIONAL = /\b(diferencia(?:l|is)|desejave\w*|preferred|nice to have|desirable|bonus|optional|opcional|not required|nao obrigator\w*)\b/
    IGNORE = /\A(about us|about the company|quem somos|sobre (a|nos)|beneficios|benefits|what we offer|our company|nossa empresa|oferecemos|our benefits|why join us|what do we offer|perks|who are we|about our culture)\b/
    RESET = /\A(responsabilidades|responsibilities|atividades|atribuicoes|what you will do|the role|descricao da vaga|conteudo|ementa)\b/
    HEADING = /\A(?:what (?:we re looking for|you bring|will you bring|you need)|it will be a perfect match if|is it you we re looking for|o que buscamos|o que voce precisa|habilidades|skills|qualificacoes|qualifications|competencias|your profile|perfil desejado)\z/
    SECTION = /\A(?:(?:minimum |required |preferred |basic |desired |technical )?(?:requirements?|qualifications?|skills(?: and experience)?)|requisitos(?: tecnicos| obrigatorios| desejaveis)?|diferenciais|nice to have|must have|pre requisitos|mandatory|obrigatorios|desejaveis)\z/
    attr_reader :technical, :conditions, :topics, :incidental, :duration

    def initialize(item)
      @learning = Opportunity::EDUCATION.key?(item.category)
      @technical, @conditions = {}, {}
      @topics = Dictionary.skills(item.title)
      text = [item.description, item.requirements].compact.join("\n")
      @incidental = !@learning && text.scan(/\bsalesforce\b/i).one? &&
        text.match?(/\b(?:such as|como|e\.g\.)[^\n.;]{0,80}\bsalesforce\b/i) &&
        !Opportunities::Normalizer.tags(item.title, text)
      parse(item.description, :description)
      parse(item.requirements, :field)
      @topics.uniq!
      @topics -= technical.keys if @learning
      if item.work_mode == "Remoto" && item.location.present? && !Dictionary.fold(item.location).match?(/\b(worldwide|anywhere|global|mundo todo)\b/)
        if Dictionary.fold(item.location).match?(/\b(only|somente|apenas|restrit[oa]|exclusiv[oa])\b/)
          conditions[:residence] ||= [:required, item.location]
        else
          conditions[:territory] ||= [:unspecified, item.location] unless conditions[:residence]
        end
      end
    end

    private

    def parse(text, section)
      text.to_s.lines.each do |line|
        line.split(/;|(?<=[.!?])\s+|,\s+(?=(?:desejável|diferencial|obrigatório|required|preferred|nice to have)\b)/i).each do |sentence|
          raw = sentence.strip
          next if raw.empty?
          words = Dictionary.fold(raw)
          section = :ignore if words.match?(IGNORE)
          section = :description if words.match?(RESET)
          next if words.match?(/\A(?:with|com) \d+ (?:years|anos)\b.*\b(?:we|our|nos|somos|nossa)\b/)
          priority = if words.match?(OPTIONAL)
            :optional
          elsif words.match?(REQUIRED)
            :required
          elsif words.match?(HEADING) || words.match?(SECTION)
            :unspecified
          end
          if priority && (raw.end_with?(":") || words.match?(SECTION) || words.match?(HEADING))
            section = priority
          end
          next if section == :ignore
          rank = priority || ([:optional, :required].include?(section) ? section : :unspecified)
          next if words.match?(/\A(?:required|preferred) skills and experience\z/)
          names = Dictionary.skills(raw)
          names.delete("Salesforce") if incidental
          if @learning && section == :description && !priority
            @topics.concat(names)
          end
          next if words.match?(/\b(no experience required|nao exige experiencia|sem pre requisitos|no prerequisites)\b/)
          explicit = section != :description || priority || words.match?(/\b(experiencia com|experience (with|in)|proficien\w*|conhecimento em|dominio de)\b/)
          candidate_requirement = section != :description || priority || words.match?(/\A(?:at least|minimum|minimo de|pelo menos|\d+ (?:years?|anos?))\b/)
          if candidate_requirement && rank != :optional && raw.match?(/\b\d+\+?\s+(?:years?|anos?)\b/i)
            @duration ||= raw
            conditions[:experience] ||= [rank, raw]
          end
          restriction = words.match?(/\b(residents? only|residencia obrigatoria|residencia exclusivamente|apenas residentes|somente residentes|us only|usa only|restrito a residentes|exclusive to residents)\b/)
          rank = :required if restriction
          classify(words, raw, rank) if restriction || explicit || words.match?(/\b(reside|residents?|residentes?|residir|residencia|based in|only|apenas|somente|work authorization|matricula ativa|fluente|fluent)\b/)
          next unless explicit
          next if @learning && section == :description && !words.match?(REQUIRED)
          next if words.match?(/\b(certified|certifica\w*|certification)\b/) && !words.match?(/\b(knowledge|experience|conhecimento|experiencia)\b/)
          names.each do |name|
            next if technical[name] && [:unspecified, :optional, :required].index(technical[name].first) >= [:unspecified, :optional, :required].index(rank)
            technical[name] = [rank, raw]
          end
        end
      end
    end

    def classify(words, raw, rank)
      fields = {
        experience: /\b(experiencia|experience|anos de pratica|years of)\b/,
        degree: /\b(gradua\w*|ensino superior|formacao academica|bachelor\w*|degree|diploma)\b/,
        certificate: /\b(certifica\w*|certified)\b/,
        enrollment: /\b(matricula ativa|matriculad\w*|cursando|currently enrolled)\b/,
        authorization: /\b(autorizacao (de|para) trabalho|work authorization|authorized to work|work permit)\b/,
        residence: /\b(reside|residents?|residentes?|residir|residencia|based in|must live|living in|only in|us only|usa only|apenas para|somente para)\b/,
        onsite: /\b(presencial|on site|onsite)\b/,
        english: /\b(ingles|english)\b/,
        spanish: /\b(espanhol|spanish)\b/
      }
      fields.each do |key, pattern|
        next if key == :experience && !words.gsub(/experience cloud/, "").match?(pattern)
        next unless words.match?(pattern)
        @conditions[key] = [rank, raw] unless conditions.dig(key, 0) == :required
      end
    end
  end
end
