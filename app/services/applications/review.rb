require "digest"

module Applications
  class Review
    class Invalid < StandardError; end

    attr_reader :fields

    def initialize(profile)
      @profile = profile
      @fields = Profile::FIELDS.to_h { |field, label| [label, profile[field]] }.compact_blank
      @fields.merge!(
        "Experiência profissional" => profile.experiences.map { |e| [e.position, e.company, e.technologies, e.description].compact_blank.join(" · ") }.join("\n"),
        "Formação" => profile.educations.map { |e| [e.course, e.institution, e.status].compact_blank.join(" · ") }.join("\n"),
        "Competências" => profile.profile_skills.where(confirmed: true).includes(:skill).map { |s| s.skill.name }.join(", "),
        "Certificações e conquistas" => profile.certifications.map { |c| "#{c.kind} · #{c.name}" }.join("\n"),
        "Níveis de interesse" => profile.seniorities.join(", ")
      )
      profile.preferences.except(*Profile::DECLARATIONS).each { |k, v| @fields[Profile::FIELDS.value?(k) ? "#{k} de preferência" : k] = Array(v).join(", ") }
      @fields.merge!(profile.application_answers.pluck(:label, :body).to_h).compact_blank!
      @profile_key = Digest::SHA256.hexdigest([profile.id, fields.sort, profile.preferences].to_json)
      @comparisons = {}
    end

    def comparison(entry)
      key = entry.resume_id
      unless @comparisons.key?(key)
        person = Compatibility::Candidate.new(@profile, entry.resume)
        @comparisons[key] = Compatibility::Catalog.new(person) if person.available?
        @comparisons[key] ||= nil
      end
      @comparisons[key]&.compare(entry.opportunity)
    end

    def digest(entry)
      item = entry.opportunity
      Digest::SHA256.hexdigest([@profile_key, entry.id, entry.mode, entry.opportunity_source_id,
        entry.destination, item.id, item.organization, item.title, item.category, item.description,
        item.requirements, item.location, item.country, item.work_mode, item.levels, item.cost, entry.platform, item.deadline, item.closed, entry.resume_id, entry.resume&.cache_key_with_version,
        entry.resume&.document&.blob&.checksum, entry.question, entry.answer, entry.required_answer].to_json)
    end

    def missing(entry)
      result = []
      item = entry.opportunity
      text = [item.requirements, item.description].compact.join("\n")
      result << "Nome completo" if @profile.full_name.blank? && text.match?(/full name required|nome completo obrigat/i)
      result << "E-mail" if @profile.email.blank? && text.match?(/e-?mail (?:is )?(?:required|obrigat)/i)
      result << "Telefone" if @profile.phone.blank? && text.match?(/(?:phone|telefone) (?:is )?(?:required|obrigat)/i)
      if !entry.resume && (entry.resume_version || text.match?(/(?:resume|cv|curr[ií]culo) (?:is )?(?:required|obrigat)|attach your resume/i))
        result << "Currículo"
      end
      result << "Resposta da empresa" if entry.required_answer? && entry.answer.blank?
      result
    end

    def state(entry)
      return entry.status unless entry.editable?
      return "unavailable" if %w[expired closed archived].include?(entry.opportunity.availability) || !Opportunities::Links.key(entry.destination)
      return "pending" if missing(entry).any?
      return "ready" if entry.status == "ready" && entry.review_digest == digest(entry)
      "preparing"
    end

    def confirm!(entries, checks)
      raise Invalid, "Selecione pelo menos um item." if checks.empty?
      raise Invalid, "A seleção mudou. Revise novamente." unless checks.keys.sort == entries.map { |e| e.id.to_s }.sort
      JobApplication.transaction do
        entries.each do |entry|
          unless entry.editable? && state(entry) == "preparing" && digest(entry) == checks[entry.id.to_s]
            raise Invalid, "Dados alterados ou pendentes. Confira novamente antes de continuar."
          end
          entry.update!(status: "ready", reviewed_at: Time.current, review_digest: digest(entry))
          entry.record!("Revisão local confirmada · #{entry.resume_version ? "currículo v#{entry.resume_version}" : "sem currículo"}")
        end
      end
    end
  end
end
