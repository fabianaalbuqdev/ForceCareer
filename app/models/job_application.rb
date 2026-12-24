class JobApplication < ApplicationRecord
  belongs_to :profile
  belongs_to :opportunity
  belongs_to :opportunity_source
  belongs_to :resume, optional: true
  has_many :application_events, dependent: :destroy

  QUEUE = { "preparing" => "Em preparação", "ready" => "Pronta para concluir no portal",
    "unknown" => "Resultado desconhecido", "failed" => "Falha informada", "cancelled" => "Cancelada" }.freeze
  TRACKING = { "submitted" => "Candidatura enviada", "waiting" => "Aguardando retorno", "review" => "Em análise",
    "test" => "Teste técnico", "hr" => "Entrevista com RH", "technical" => "Entrevista técnica",
    "final" => "Etapa final", "offer" => "Proposta recebida", "approved" => "Aprovada",
    "rejected" => "Não selecionada", "closed" => "Processo encerrado", "withdrawn" => "Desistência" }.freeze
  EDUCATION = TRACKING.slice("review", "rejected", "closed", "withdrawn").merge(
    "submitted" => "Inscrição enviada", "waiting" => "Aguardando resultado", "enrolled" => "Inscrição confirmada").freeze
  MODES = { "manual" => "Manual", "assisted" => "Manual assistida" }.freeze
  validates :mode, inclusion: { in: MODES.keys }
  validates :status, inclusion: { in: (QUEUE.keys + TRACKING.keys + EDUCATION.keys).uniq }
  validates :opportunity_id, uniqueness: { scope: :profile_id }
  validates :question, :recruiter, :next_step, length: { maximum: 250 }
  validates :answer, length: { maximum: 4000 }
  validate do
    errors.add(:base, "Origem inválida.") unless opportunity_source&.opportunity_id == opportunity_id
    errors.add(:base, "Currículo inválido.") if resume && resume.profile_id != profile_id
    errors.add(:base, "Informe a pergunta.") if question.blank? && (answer.present? || required_answer?)
  end

  def education? = Opportunity::EDUCATION.key?(opportunity.category)
  def kind = education? ? "Inscrição" : "Candidatura"
  def tracking = education? ? EDUCATION : TRACKING
  def label(key = status) = QUEUE[key] || tracking[key] || TRACKING[key] || EDUCATION[key]
  def editable? = %w[preparing ready].include?(status)
  def destination = opportunity_source.apply_url.presence || opportunity_source.url
  def platform
    source = opportunity_source.source
    source.lever? ? "Lever · #{source.name}" : source.name
  end

  def transitions(state)
    case state
    when "preparing", "pending", "unavailable" then %w[cancelled]
    when "ready" then %w[submitted unknown failed cancelled]
    when "unknown" then %w[submitted failed]
    when "failed", "cancelled" then %w[preparing]
    else tracking.keys - ["submitted", status]
    end
  end

  def record!(action, note: nil, origin: "user")
    application_events.create!(status: status, action: action, note: note, origin: origin)
  end
end
