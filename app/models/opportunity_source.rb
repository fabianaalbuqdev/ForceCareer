class OpportunitySource < ApplicationRecord
  belongs_to :source
  belongs_to :opportunity
  before_validation do
    self.canonical = Opportunities::Links.key(url)
    self.apply_key = Opportunities::Links.key(apply_url) if apply_url.present?
    self.apply_key = nil if apply_url.blank?
  end
  validates :canonical, presence: { message: "Informe um link HTTPS público válido." }
  validates :apply_key, presence: { message: "Confira o link de inscrição." }, if: -> { apply_url.present? }
end
