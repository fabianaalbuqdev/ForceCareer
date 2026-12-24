class Specialty < ApplicationRecord
  GROUPS = {
    "Funções profissionais" => %w[Administrator Developer Consultant Architect QA].map { |role| "Salesforce #{role}" } + ["Salesforce Business Analyst"],
    "Produtos e plataformas" => ["Agentforce", "Salesforce AI", "Salesforce Data", "Marketing Cloud", "Sales Cloud", "Service Cloud", "Experience Cloud", "Salesforce CPQ", "Revenue Cloud", "MuleSoft",
      "Salesforce Field Service", "Salesforce Industries", "CRM Analytics", "Data Cloud", "Data 360", "Salesforce Flow"],
    "Especialidades técnicas" => ["Salesforce DevOps", "Salesforce Integration", "Apex", "Lightning Web Components"]
  }.freeze
  validates :name, presence: true, uniqueness: true
end
