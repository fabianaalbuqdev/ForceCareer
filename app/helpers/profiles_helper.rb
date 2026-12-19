module ProfilesHelper
  TABS = { "overview" => "Visão geral", "resumes" => "Currículos", "details" => "Dados profissionais",
    "experiences" => "Experiências", "educations" => "Formação acadêmica", "certifications" => "Certificações e conquistas",
    "profile_skills" => "Competências", "preferences" => "Preferências" }.freeze

  ENTRIES = {
    "experiences" => { company: "Empresa", position: "Cargo", contract: "Vínculo", started_on: "Início",
      ended_on: "Término", current: "Trabalho aqui atualmente", technologies: "Tecnologias", description: "Atividades" },
    "educations" => { institution: "Instituição", course: "Curso", level: "Nível", status: "Situação",
      started_on: "Início", ended_on: "Conclusão ou previsão", description: "Descrição" },
    "certifications" => { name: "Nome", kind: "Tipo de conquista", issuer: "Instituição emissora",
      issued_on: "Emissão", expires_on: "Validade", credential: "Identificador opcional", verification_url: "Link de verificação" },
    "profile_skills" => { name: "Competência", confirmed: "Já possuo", desired: "Quero aprender ou aperfeiçoar" }
  }.freeze
end
