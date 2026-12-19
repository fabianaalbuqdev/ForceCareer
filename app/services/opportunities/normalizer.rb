module Opportunities
  module Normalizer
    PRODUCTS = ["Salesforce", "Agentforce", "MuleSoft", "Lightning Web Components", "Sales Cloud",
      "Service Cloud", "Marketing Cloud", "Experience Cloud", "Revenue Cloud", "Salesforce CPQ"].freeze
    TERMS = (PRODUCTS + Specialty::GROUPS.values.flatten + %w[Apex LWC SOQL SOSL] +
      ["Data Cloud", "Data 360", "Salesforce Flow", "JavaScript", "REST"]).uniq.freeze
    LEVELS = { "Estágio" => /\b(intern(ship)?|estagi[aá]ri[oa]|est[aá]gio)\b/i,
      "Trainee" => /\btrainee\b/i, "Júnior" => /\b(jr|j[uú]nior)\b/i, "Pleno" => /\b(pleno|mid.level)\b/i,
      "Sênior" => /\b(sr|s[eê]nior)\b/i, "Especialista" => /\b(especialista|specialist)\b/i }.freeze
    MODES = { "remote" => "Remoto", "on-site" => "Presencial", "hybrid" => "Híbrido" }.freeze

    def self.clean(value)
      return if value.blank?
      raise ArgumentError unless value.is_a?(String) && value.valid_encoding?
      fragment = Nokogiri::HTML5.fragment(value.first(60_000), max_tree_depth: 60)
      fragment.css("script,style,iframe,object,svg").remove
      fragment.css("p,li,br,div").each { |element| element.add_next_sibling("\n") }
      fragment.text.lines.map(&:squish).reject(&:empty?).join("\n").presence
    end

    def self.country(value)
      { "br" => "Brasil", "brasil" => "Brasil", "brazil" => "Brasil", "fr" => "França", "us" => "Estados Unidos" }.fetch(value.to_s.downcase, value)
    end

    def self.tags(title, description)
      text = "#{title}\n#{description}"
      terms = TERMS.select { |term| text.match?(/(?<![[:alnum:]])#{Regexp.escape(term)}(?![[:alnum:]])/i) }
      title_match = PRODUCTS.find { |term| title.match?(/\b#{Regexp.escape(term)}\b/i) }
      contextual = text.match?(/\b(?:implement\w*|configur\w*|desenvolv\w*|develop\w*|administr\w*|integra\w*|arquitet\w*|consult\w*)\s+(?:(?:de|do|no|em|com|para|on|in|the|plataforma|soluções|solutions|platform)\s+){0,4}salesforce\b/i)
      specific = terms & ["SOQL", "SOSL", "Salesforce Flow", "Lightning Web Components", "Agentforce", "MuleSoft", "Salesforce CPQ"]
      return unless title_match || contextual || specific.any? || (terms & %w[Apex LWC]).size == 2
      areas = terms & Specialty::GROUPS.values.flatten
      areas << "Lightning Web Components" if terms.include?("LWC")
      if terms.include?("Salesforce")
        { "Developer" => /develop|desenvolv/i, "Administrator" => /admin/i, "Architect" => /architect|arquit/i,
          "Consultant" => /consult/i, "Business Analyst" => /business analyst|analista de neg/i,
          "Integration" => /integration|integração/i }.each { |role, pattern| areas << "Salesforce #{role}" if title.match?(pattern) }
      end
      { evidence: title_match ? "#{title_match} no título" : "Contexto técnico: #{terms.join(', ')}",
        technologies: terms, areas: areas.uniq.presence || ["Salesforce"] }
    end

    def self.call(row, manual: false)
      data = row.symbolize_keys
      %i[title organization description requirements benefits location country contract compensation notes].each do |field|
        data[field] = clean(data[field])
      end
      data[:title] = data[:title].to_s.squish
      return if data[:title].blank?
      data[:country] = country(data[:country])
      match = tags(data[:title], [data[:description], data[:requirements]].join("\n"))
      return unless match
      unless manual
        data[:levels] = LEVELS.select { |_, pattern| data[:title].match?(pattern) }.keys
        data[:category] = if data[:levels].include?("Estágio")
          "internship"
        elsif data[:levels].include?("Trainee")
          "trainee"
        else
          "job"
        end
        data[:work_mode] = MODES[data[:work_mode]]
        data[:contract] = { "homeoffice" => nil, "internship" => "Estágio", "freelance" => "Freelancer" }.fetch(data[:contract].to_s.downcase, data[:contract])
      end
      data.merge(match)
    end
  end
end
