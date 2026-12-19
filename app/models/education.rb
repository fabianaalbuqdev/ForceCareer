class Education < ApplicationRecord
  belongs_to :profile
  validates :course, :institution, presence: { message: "Informe instituição e curso." }
  validate do
    errors.add(:base, "A conclusão deve ser posterior ou igual ao início.") if started_on && ended_on && ended_on < started_on
  end
end
