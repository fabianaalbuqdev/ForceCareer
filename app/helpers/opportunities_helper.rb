module OpportunitiesHelper
  MANUAL = {
    "Salesforce Careers" => ["https://careers.salesforce.com/", "Vagas e programas"],
    "LinkedIn" => ["https://www.linkedin.com/jobs/", "Vagas"],
    "Gupy" => ["https://portal.gupy.io/", "Vagas e estágios"],
    "Indeed" => ["https://br.indeed.com/", "Vagas"],
    "Glassdoor" => ["https://www.glassdoor.com.br/", "Vagas"],
    "Vagas.com.br" => ["https://www.vagas.com.br/", "Vagas e trainee"],
    "Trailhead" => ["https://trailhead.salesforce.com/pt-BR/", "Trilhas e certificações"],
    "Trailblazer Community" => ["https://trailblazercommunitygroups.com/", "Encontros da comunidade"],
    "Salesforce Events" => ["https://www.salesforce.com/events/", "Eventos e workshops"],
    "Salesforce Developers" => ["https://developer.salesforce.com/", "Projetos e materiais técnicos"]
  }.freeze

  def external_link(label, url)
    return "Link indisponível" unless Opportunities::Links.key(url)
    link_to label, url, target: "_blank", rel: "noopener noreferrer", class: "external"
  end

  def search_summary(run)
    filter_summary(run.filters)
  end

  def filter_summary(filters)
    labels = { "country" => "País", "location" => "Localização", "organization" => "Empresa ou instituição",
      "levels" => "Níveis", "category" => "Tipo", "area" => "Área", "work_mode" => "Modalidade",
      "contract" => "Contratação", "language" => "Idioma", "source" => "Fonte", "state" => "Disponibilidade",
      "cost" => "Custo", "published" => "Publicação desde", "found" => "Identificação desde", "deadline" => "Prazo até",
      "saved" => "Favoritas", "fresh" => "Novas", "sort" => "Ordem" }
    values = { "category" => Opportunity::CATEGORIES, "state" => Opportunity::STATES,
      "cost" => Opportunity::COSTS, "source" => Source::NAMES, "sort" => Opportunities::Query::SORTS }
    filters.map do |key, value|
      translated = Array(value).map { |v| values.dig(key, v) || { "?" => "Não informado", "1" => "Sim" }.fetch(v, v) }
      "#{labels[key]}: #{translated.join(', ')}"
    end.join(" · ").presence || "Nenhum"
  end

  def filter_options
    { "levels" => ["Nível anunciado", Profile::LEVELS + ["?"]],
      "area" => ["Especialidade", Specialty::GROUPS.values.flatten + ["Salesforce"]],
      "work_mode" => ["Modalidade", Opportunity::MODES + ["?"]],
      "contract" => ["Contratação", (Profile::CHOICES["Contratação"] + Opportunity.distinct.pluck(:contract).compact_blank + ["?"]).uniq],
      "language" => ["Idioma", Profile::CHOICES["Idiomas"] + ["?"]] }
  end
end
