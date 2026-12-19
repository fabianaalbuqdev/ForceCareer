class Skill < ApplicationRecord
  ALIASES = { "lwc" => "lightning web components", "data 360" => "data cloud", "rails" => "ruby on rails" }.freeze
  validates :name, presence: { message: "Informe a competência." }, length: { maximum: 100 }
  validates :key, uniqueness: { message: "Essa competência já foi cadastrada." }
  before_validation do
    self.name = name.to_s.squish
    normalized = name.downcase
    self.key = ALIASES.fetch(normalized, normalized)
  end
end
