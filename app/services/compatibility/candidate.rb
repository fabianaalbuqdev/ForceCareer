require "digest"

module Compatibility
  class Candidate
    attr_reader :skills, :goals, :experience, :certificates, :education, :preferences, :country, :label, :signature
    PRIORITY = { interest: 0, mention: 1, study: 2, project: 3, extracted: 4, denied: 5, confirmed: 6 }.freeze

    def initialize(profile, resume = nil)
      @skills = {}
      @goals = Dictionary.skills(profile.goal) + profile.specialties.flat_map { |s| Dictionary.skills(s.name) }
      @preferences = profile.preferences.merge("Níveis" => profile.seniorities)
      @country = profile.country
      @label = resume ? "Currículo v#{resume.version} · #{Resume::STATES.fetch(resume.state)} + perfil" : "Apenas perfil"
      if resume
        reviewed = resume.state == "reviewed"
        read(reviewed ? resume.reviewed_text : resume.extracted_text, reviewed ? "Texto revisado" : "Extração sem revisão", :mention)
      end
      read(profile.summary, "Resumo do perfil", :mention)
      @experience = profile.experiences.map do |job|
        text = [job.position, job.technologies, job.description].compact.join("\n")
        read(text, "Experiência cadastrada", :confirmed)
        Dictionary.fold(text)
      end
      @education = profile.educations.map do |entry|
        read([entry.course, entry.description].compact.join("\n"), "Formação cadastrada", :study)
        Dictionary.fold([entry.level, entry.course, entry.status].join(" "))
      end
      @certificates = profile.certifications.filter_map do |entry|
        official = entry.kind == "Certificação profissional" && (!entry.expires_on || entry.expires_on >= Date.current)
        read(entry.name, entry.kind, official ? :confirmed : :study)
        Dictionary.fold(entry.name) if official
      end
      profile.profile_skills.includes(:skill).each do |entry|
        names = Dictionary.skills(entry.skill.name)
        @goals.concat(names) if entry.desired?
        names.each { |name| @skills[name] = [:confirmed, "Competência confirmada · #{entry.origin}"] } if entry.confirmed?
      end
      @goals.uniq!
      @signature = Digest::SHA256.hexdigest([resume&.id, label, skills, goals, experience, education,
        certificates, preferences, country].to_json)
    end

    def available?
      [skills, goals, experience, education, certificates].any?(&:present?) ||
        Profile::DECLARATIONS.any? { |key| preferences[key].present? }
    end

    def match(name)
      status, source = skills[name]
      return [:met, source] if status == :confirmed
      return [:no, source] if status == :denied
      bases = Array(Dictionary::RELATED[name]).select { |key| skills.dig(key, 0) == :confirmed }
      if bases.any?
        reason = "#{bases.join(', ')} pode ajudar no aprendizado de #{name}, sem comprovar domínio."
        return [status && status != :interest ? :partial : :transfer, [source, reason].compact.join(" · "), true]
      end
      return [:missing, source] if status.nil? || status == :interest
      [:partial, source]
    end

    private

    def read(text, origin, default)
      text.to_s.gsub(/\S+@\S+|https?:\/\/\S+/i, " ").split(/[\n;.!?]+|\s+(?:mas|but|porém)\s+/i).each.with_index(1) do |line, index|
        next if line.match?(/\A\s*(?:nome|name|idade|sexo|gênero|estado civil|religião|endereço|telefone|e-mail)\s*:/i)
        terms = Dictionary.skills(line)
        next if terms.empty?
        normalized = Dictionary.fold(line)
        status, context = case normalized
        when /\b(nao (tenho|possuo|conheco|domino|sei)|sem experiencia|no experience|no knowledge|never used)\b/
          [:denied, "Negação explícita"]
        when /\b(interesse|quero aprender|interested in|pretendo)\b/ then [:interest, "Interesse"]
        when /\b(estud\w*|curso|aprendendo|learning|studying|training|course)\b/ then [:study, "Estudo"]
        when /\b(projeto|project)\b/ then [:project, "Projeto"]
        when /\b(experiencia|experience|trabalhei|worked)\b/ then [default == :confirmed ? :confirmed : :extracted, "Experiência mencionada"]
        else [default, default == :confirmed ? "Declarada" : "Menção sem proficiência confirmada"]
        end
        if status == :denied && origin == "Extração sem revisão"
          status = :mention
        elsif status == :extracted && origin == "Texto revisado" &&
            normalized.match?(/\b(trabalhei com|worked with|experiencia profissional (com|em)|professional experience (with|in))\b/)
          status = :confirmed
          context = "Uso profissional declarado"
        end
        terms.each do |name|
          previous = skills.dig(name, 0)
          next if previous && PRIORITY.fetch(previous) > PRIORITY.fetch(status)
          skills[name] = [status, "#{origin} · trecho #{index} · #{context}"]
        end
      end
    end
  end
end
