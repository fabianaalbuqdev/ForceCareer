class ApplicationAnswer < ApplicationRecord
  belongs_to :profile
  LABELS = ["Apresentação pessoal", "Mensagem para recrutadores", "Transição de carreira",
    "Disponibilidade de horário", "Nível de inglês", "Previsão de conclusão da graduação",
    "Experiência com Salesforce", "Experiência com outras tecnologias", "Interesse em estágio ou trainee",
    "Disponibilidade para viagens"].freeze
  validates :label, inclusion: { in: LABELS }, uniqueness: { scope: :profile_id }
  validates :body, presence: true, length: { maximum: 4000 }
end
