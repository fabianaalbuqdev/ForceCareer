class Certification < ApplicationRecord
  TYPES = ["Certificação profissional", "Curso concluído", "Badge", "Superbadge", "Trilha de aprendizagem", "Treinamento", "Outra conquista"].freeze
  belongs_to :profile
  validates :name, presence: { message: "Informe o nome da conquista." }
  validates :kind, inclusion: { in: TYPES, message: "Selecione o tipo da conquista." }
  validates :verification_url, professional_url: true
  validate do
    errors.add(:base, "Confira as datas da conquista.") if issued_on && (issued_on.future? || (expires_on && expires_on < issued_on))
  end
end
