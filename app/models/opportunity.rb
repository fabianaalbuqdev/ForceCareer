class Opportunity < ApplicationRecord
  JOBS = { "job" => "Vaga profissional", "internship" => "Estágio", "trainee" => "Trainee", "pool" => "Banco de talentos" }.freeze
  EDUCATION = { "course" => "Curso", "bootcamp" => "Bootcamp", "project" => "Projeto prático", "event" => "Evento",
    "workshop" => "Workshop", "training" => "Treinamento", "path" => "Trilha", "certification" => "Certificação",
    "voucher" => "Voucher ou desconto", "mentoring" => "Mentoria" }.freeze
  CATEGORIES = JOBS.merge(EDUCATION).freeze
  COSTS = { "unknown" => "Custo não informado", "free" => "Gratuita", "partial" => "Parcialmente gratuita",
    "paid" => "Paga", "grant" => "Com bolsa", "discount" => "Com desconto", "voucher" => "Com voucher" }.freeze
  STATES = { "available" => "Disponível segundo a fonte", "unknown" => "Disponibilidade não confirmada",
    "expired" => "Expirada", "closed" => "Encerrada", "archived" => "Arquivada" }.freeze
  MODES = %w[Remoto Híbrido Presencial].freeze
  has_many :opportunity_sources, dependent: :destroy
  has_many :sources, through: :opportunity_sources
  has_many :opportunity_specialties, dependent: :destroy
  has_many :specialties, through: :opportunity_specialties
  scope :learning, -> { where(category: EDUCATION.keys) }
  scope :visible, -> { where(archived_at: nil) }
  validates :title, :evidence, presence: { message: "Informe o título e uma relação clara com Salesforce." }
  validates :category, inclusion: { in: CATEGORIES.keys }
  validates :cost, inclusion: { in: COSTS.keys }
  validates :work_mode, inclusion: { in: MODES }, allow_blank: true
  validates :title, length: { maximum: 350 }
  validate do
    errors.add(:base, "Prazo anterior à publicação.") if deadline && published_on && deadline < published_on
    errors.add(:base, "Nível inválido.") unless (levels - Profile::LEVELS).empty?
  end

  def self.by_state(state)
    return where.not(archived_at: nil) if state == "archived"
    return visible.where(closed: true) if state == "closed"
    open_items = visible.where(closed: false)
    return open_items.where(deadline: ...Date.current) if state == "expired"
    current = open_items.where("deadline IS NULL OR deadline >= ?", Date.current)
    case state
    when "available" then current.where(verified_at: 7.days.ago..)
    when "unknown" then current.where("verified_at IS NULL OR verified_at < ?", 7.days.ago)
    else visible
    end
  end

  def remote_scope
    return "Remoto global segundo a fonte" if location.to_s.match?(/\A(worldwide|anywhere|global|mundo todo)\z/i)
    return "Remoto no Brasil" if country == "Brasil"
    return "Localização não informada" if country.blank? && location.blank?
    "Confira a restrição geográfica na fonte. Elegibilidade no Brasil não confirmada."
  end

  def availability
    return "archived" if archived_at
    return "closed" if closed
    return "expired" if deadline && deadline < Date.current
    verified_at && verified_at >= 7.days.ago ? "available" : "unknown"
  end
end
