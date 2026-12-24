module Opportunities
  module Normalizer
    PRODUCTS = ["Salesforce", "Agentforce", "MuleSoft", "Lightning Web Components", "Sales Cloud",
      "Service Cloud", "Marketing Cloud", "Experience Cloud", "Revenue Cloud", "Salesforce CPQ"].freeze
    TERMS = (PRODUCTS + Specialty::GROUPS.values.flatten + %w[Apex LWC SOQL SOSL] +
      ["Data Cloud", "Data 360", "Salesforce Flow", "JavaScript", "REST"]).uniq.freeze
    LEVELS = { "Estágio" => /\b(intern(ship)?|estagi[aá]ri[oa]|est[aá]gio)\b/i,
      "Trainee" => /\b(trainee|graduate program)\b/i, "Júnior" => /\b(jr|entry[ -]level|j[uú]nior)\b/i, "Pleno" => /\b(pleno|pl(?!\/sql)|mid[ -]?level)\b/i,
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
      normalize = ->(value) { value.gsub(/\b(?:SFDC|sales[ -]force|saleforce|salesfoce|salesfroce)\b/i, "Salesforce") }
      title = normalize.call(title).gsub(/marketing clould/i, "Marketing Cloud")
      text = normalize.call("#{title}\n#{description}")
      terms = TERMS.select { |term| text.match?(/(?<![[:alnum:]])#{Regexp.escape(term)}(?![[:alnum:]])/i) }
      title_match = PRODUCTS.find { |term| title.match?(/\b#{Regexp.escape(term)}\b/i) }
      contextual = text.match?(/\b(?:implement\w*|configur\w*|desenvolv\w*|develop\w*|administr\w*|integra\w*|arquitet\w*|consult\w*)\s+(?:(?:de|do|no|em|com|para|on|in|the|plataforma|soluções|solutions|platform)\s+){0,4}salesforce\b/i)
      specific = terms & ["SOQL", "SOSL", "Salesforce Flow", "Lightning Web Components", "Agentforce", "MuleSoft", "Salesforce CPQ"]
      contextual ||= text.match?(/\bsalesforce\s+(?:admin\w*|develop\w*|consult\w*|architect\w*|field service|industries|platform|cpq|devops|qa|business analyst|crm analytics)\b/i)
      contextual ||= text.match?(/\b(?:SFMC|SFDX|OmniStudio)\b/i) && terms.intersect?(%w[Salesforce Apex LWC])
      # Product mentions in lists of tools are insufficient evidence for a generic role.
      development = (terms & %w[Apex LWC]).size == 2 || terms.intersect?(["SOQL", "SOSL", "Lightning Web Components"])
      repeated = text.scan(/\bsalesforce\b/i).size >= 2
      product_work = specific.any? && text.match?(/\b(?:implement\w*|configur\w*|develop\w*|desenvolv\w*|administr\w*)\s+(?:de |do |the )?(?:mulesoft|agentforce|salesforce flow|salesforce cpq)\b/i)
      return unless title_match || development || product_work || (contextual && (repeated || specific.any?)) ||
        text.match?(/\b(?:desenvolv\w*|implement\w*|administr\w*|develop\w*|configur\w*)\s+(?:(?:de|do|no|em|on|the)\s+)?salesforce\b/i)
      areas = terms & Specialty::GROUPS.values.flatten
      areas << "Lightning Web Components" if terms.include?("LWC")
      areas << "Salesforce Data" if terms.intersect?(["Data Cloud", "Data 360"])
      if terms.include?("Salesforce")
        { "Salesforce QA" => /\bQA\b|quality assurance/i, "Salesforce DevOps" => /devops/i,
          "Salesforce Field Service" => /field service|\bFSL\b/i, "Salesforce CPQ" => /\bCPQ\b/i,
          "Marketing Cloud" => /\bSFMC\b/i }.each { |area, pattern| areas << area if text.match?(pattern) }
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
        announced = [data[:title], clean(data.delete(:announced_level))].compact.join(" ")
        data[:levels] = LEVELS.select { |_, pattern| announced.match?(pattern) }.keys
        data[:category] = if data[:title].match?(/\b(banco de talentos|talent pool)\b/i)
          "pool"
        elsif data[:title].match?(/\A(?:salesforce )?bootcamp\b/i) && !data[:title].match?(/instrutor|trainer|mentor|instructor/i)
          "bootcamp"
        elsif data[:levels].include?("Estágio")
          "internship"
        elsif data[:levels].include?("Trainee")
          "trainee"
        else
          "job"
        end
        data[:work_mode] = MODES[data[:work_mode]]
        data[:country] ||= "Brasil" if data[:location].to_s.match?(/\A(?:brasil|brazil|br)\z/i)
        data[:contract] = { "homeoffice" => nil, "internship" => "Estágio", "freelance" => "Freelancer" }.fetch(data[:contract].to_s.downcase, data[:contract])
      end
      data.merge(match)
    end
  end
end
