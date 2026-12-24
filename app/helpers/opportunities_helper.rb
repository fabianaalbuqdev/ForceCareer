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

  DIRECTORIES = {
    "Programas, comunidades e certificações" => {
      "Sottelli · Training Force" => "https://www.sottelli.com/training-force",
      "TAAK · Carreiras" => "https://taak.com.br/carreiras-salesforce",
      "TO Brasil · Programas" => "https://to-brasil.com/vagas/",
      "Reforce · Academy" => "https://reforcetalent.com/academy",
      "DIO · Bootcamps" => "https://www.dio.me/bootcamp",
      "SoftServe · Salesforce Administrator" => "https://career.softserveinc.com/en-us/technology/course/salesforce-administrator",
      "Salesforce Saturday · Referência histórica" => "https://trailhead.salesforce.com/pt-BR/trailblazer-community/groups/0F930000000fxljCAA",
      "Grupo de Campinas" => "https://trailblazercommunitygroups.com/salesforce-developer-group-campinas-brazil/",
      "Salesforce Developers · Eventos" => "https://developer.salesforce.com/events",
      "Trailhead Academy" => "https://trailheadacademy.salesforce.com/",
      "Vouchers · Critérios oficiais" => "https://help.salesforce.com/s/articleView?id=005461883&language=pt_BR&type=1",
      "AppExchange · Diretório de parceiros" => "https://appexchange.salesforce.com/"
    },
    "Empresas no Brasil" => {
      "Sottelli" => "https://jobs.quickin.io/sottelli/jobs",
      "TAAK" => "https://taak.com.br/carreiras-salesforce",
      "TO Brasil" => "https://to-brasil.com/oportunidades/",
      "Everymind · Diretório de parceiros" => "https://appexchange.salesforce.com/appxListingDetail?listingId=a0N3000000E6WFLEA3",
      "Reforce" => "https://www.reforcetalent.com.br/",
      "FCamara" => "https://fcamara.gupy.io/",
      "BRQ Digital Solutions" => "https://www.brq.com/carreiras",
      "NTT DATA Brasil" => "https://careers.nttdata.com/br/pt",
      "Deloitte Brasil" => "https://www.deloitte.com/br/pt/careers.html",
      "Accenture Brasil" => "https://www.accenture.com/br-pt/careers/explore-careers/area-of-interest/salesforce-careers",
      "Capgemini Brasil" => "https://careers.capgemini.com/",
      "IBM Brasil" => "https://www.ibm.com/br-pt/careers/consulting",
      "Globant" => "https://career.globant.com/",
      "Compass UOL" => "https://compass.gupy.io/",
      "Stefanini" => "https://vagasstefanini.gupy.io/",
      "Quality Digital" => "https://qualitydigital.global/carreira/",
      "GFT Brasil" => "https://jobs.gft.com/",
      "Reply Brasil" => "https://jobs.quickin.io/reply/jobs",
      "Infosys Brasil" => "https://digitalcareers.infosys.com/infosys/global-careers-portuguese",
      "Cognizant Brasil" => "https://careers.cognizant.com/latam-pt/",
      "Wipro Brasil" => "https://careers.wipro.com/",
      "Tata Consultancy Services Brasil" => "https://www.tcs.com/careers/brazil"
    },
    "Empresas internacionais" => {
      "EPAM" => "https://careers.epam.com/en/jobs/salesforce",
      "Slalom" => "https://www.slalom.com/us/en/careers",
      "Publicis Sapient" => "https://careers.publicissapient.com/",
      "PwC" => "https://jobs-us.pwc.com/us/en/c/technology-jobs?s=1",
      "KPMG" => "https://www.kpmguscareers.com/",
      "EY" => "https://careers.ey.com/",
      "SoftServe" => "https://career.softserveinc.com/en-us/technology/course/salesforce-engineer",
      "Endava" => "https://careers.smartrecruiters.com/Endava",
      "Persistent Systems" => "https://careers.persistent.com/",
      "Nagarro" => "https://www.nagarro.com/en/careers",
      "Valtech" => "https://www.valtech.com/career/jobs/",
      "CGI" => "https://www.cgi.com/en/careers",
      "Sopra Steria" => "https://careers.soprasteria.com/"
    }
  }.freeze

  def result_location(item)
    location = item.location
    country = item.country
    location = nil if country.present? && Opportunities::Normalizer.country(location) == country
    if item.work_mode == "Remoto"
      return [location, "Remoto no Brasil"] if country == "Brasil"
      return [item.remote_scope] if item.remote_scope.start_with?("Remoto global")
      return [location, country, "Remoto", item.remote_scope]
    end
    [location, country, item.work_mode]
  end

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
      "cost" => Opportunity::COSTS, "source" => (@source_names ||= Source.names), "sort" => Opportunities::Query::SORTS }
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
