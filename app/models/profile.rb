class Profile < ApplicationRecord
  has_many :job_applications, dependent: :destroy
  has_many :application_answers, dependent: :destroy
  has_many :resumes, dependent: :restrict_with_error
  has_many :experiences, dependent: :destroy
  has_many :educations, dependent: :destroy
  has_many :certifications, dependent: :destroy
  has_many :profile_skills, dependent: :destroy
  has_many :skills, through: :profile_skills
  has_many :profile_specialties, dependent: :destroy
  has_many :specialties, through: :profile_specialties

  FIELDS = {
    "full_name" => "Nome completo", "display_name" => "Nome profissional", "headline" => "Título profissional",
    "goal" => "Objetivo de carreira", "email" => "E-mail", "phone" => "Telefone", "city" => "Cidade",
    "region" => "Estado", "country" => "País", "summary" => "Resumo profissional",
    "linkedin" => "LinkedIn", "github" => "GitHub", "trailblazer" => "Trailblazer",
    "portfolio" => "Portfólio", "other_link" => "Outro link profissional"
  }.freeze
  LEVELS = %w[Estágio Trainee Júnior Pleno Sênior Especialista].freeze
  CHOICES = {
    "Modalidade" => %w[Remoto Híbrido Presencial],
    "Contratação" => %w[Estágio CLT PJ Temporário Freelancer Outros],
    "Idiomas" => %w[Português Inglês Espanhol Outros],
    "Objetivos" => ["Vagas profissionais", "Estágios", "Trainees", "Bootcamps", "Cursos gratuitos", "Projetos práticos", "Eventos", "Certificações", "Vouchers",
      "Bancos de talentos", "Cursos", "Trilhas", "Mentorias", "Workshops", "Treinamentos"],
    "Mobilidade" => ["Aceito mudança", "Tenho interesse em oportunidades internacionais"]
  }.freeze
  DECLARATIONS = ["Inglês fluente", "Espanhol fluente", "Matrícula ativa", "Disponibilidade presencial"].freeze
  LOCATION = ["Cidade", "Estado", "País", "Disponibilidade profissional", "Pretensão salarial"].freeze

  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP, message: "Informe um e-mail válido." }, allow_blank: true
  validates :linkedin, :github, :portfolio, :trailblazer, :other_link, professional_url: true
  validate do
    errors.add(:base, "Selecione níveis válidos.") unless seniorities.is_a?(Array) && (seniorities - LEVELS).empty? && seniorities.uniq == seniorities
    preferences.each do |key, value|
      valid = if DECLARATIONS.include?(key)
        %w[Sim Não].include?(value)
      elsif CHOICES.key?(key)
        value.is_a?(Array) && (value - CHOICES[key]).empty?
      else
        LOCATION.include?(key) && value.is_a?(String) && value.size <= 200
      end
      errors.add(:base, "Revise as preferências.") unless valid
    end
    FIELDS.each do |field, label|
      errors.add(:base, "#{label} excede o limite.") if self[field].to_s.length > (%w[summary goal].include?(field) ? 6000 : 500)
    end
  end

  def self.local
    find_or_initialize_by(id: 1)
  end

  def save_fields!(values, source: "manual")
    values.each do |key, value|
      next if self[key].to_s == value.to_s
      sources[key] = source
      self[key] = value
    end
    save!
  end

  def active_resume
    resumes.find_by(is_default: true)
  end

  def preferences_set?
    seniorities.any? || preferences.values.any?(&:present?) || specialties.exists?
  end

  def overview
    active = active_resume
    [active ? "Currículo v#{active.version} revisado" : "Sem currículo ativo",
      "Competências confirmadas: #{profile_skills.where(confirmed: true).count}",
      preferences_set? ? "Preferências configuradas" : "Preferências em aberto"].join(" · ")
  end
end
