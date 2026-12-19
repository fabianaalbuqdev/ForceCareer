class Experience < ApplicationRecord
  belongs_to :profile
  validates :company, :position, presence: { message: "Informe empresa e cargo." }
  validate do
    errors.add(:base, "Experiência atual não deve ter data de término.") if current && ended_on
    errors.add(:base, "Confira as datas da experiência.") if started_on && (started_on.future? || (ended_on && ended_on < started_on))
  end
end
