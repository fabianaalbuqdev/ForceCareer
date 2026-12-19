class Specialty < ApplicationRecord
  GROUPS = {
    "Funções profissionais" => %w[Administrator Developer Consultant Architect QA].map { |role| "Salesforce #{role}" } + ["Salesforce Business Analyst"],
    "Produtos e plataformas" => ["Agentforce", "Salesforce AI", "Salesforce Data", "Marketing Cloud", "Sales Cloud", "Service Cloud", "Experience Cloud", "Salesforce CPQ", "Revenue Cloud", "MuleSoft"],
    "Especialidades técnicas" => ["Salesforce DevOps", "Salesforce Integration", "Apex", "Lightning Web Components"]
  }.freeze
  validates :name, presence: true, uniqueness: true
end
