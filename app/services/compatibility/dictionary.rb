module Compatibility
  module Dictionary
    def self.fold(value)
      I18n.transliterate(value.to_s).downcase.gsub(/[^a-z0-9]+/, " ").strip
    end

    # First spelling is the display name. Longest expressions win.
    TERMS = <<~TERMS.lines.map { |line| line.strip.split("|") }.freeze
      Salesforce|SFDC
      Salesforce Administrator|Salesforce Admin|Administrador Salesforce|Administradora Salesforce
      Salesforce Developer|Desenvolvedor Salesforce|Desenvolvedora Salesforce
      CRM
      Custom Objects|Objetos personalizados|Objeto personalizado
      Standard Objects|Objetos padrão
      Custom Fields|Campos personalizados
      Lookup Relationships|Relacionamentos de pesquisa
      Master-Detail Relationships|Mestre detalhe
      Record Types|Tipos de registro
      Page Layouts|Layouts de página
      Dynamic Forms|Formulários dinâmicos
      Lightning App Builder|Criador de aplicativos Lightning
      Profiles|Perfis Salesforce
      Permission Sets|Conjuntos de permissões
      Sharing Rules|Regras de compartilhamento
      Reports|Relatórios
      Dashboards|Painéis
      Salesforce Flow|Salesforce Flows|Flow Builder|Fluxos Salesforce
      Validation Rules|Regras de validação
      Data Import|Importação de dados
      Data Loader
      Apex
      SOQL
      SOSL
      Lightning Web Components|Lightning Web Component|LWC
      Aura Components|Componentes Aura
      Visualforce
      Triggers|Apex Triggers|Gatilhos Apex
      Apex Classes|Classes Apex
      Batch Apex
      Queueable Apex
      Scheduled Apex
      Apex Testing|Apex Tests|Testes Apex|Testes unitários Apex
      Governor Limits|Limites de governança
      DML
      Salesforce APIs|Salesforce API|APIs Salesforce
      Salesforce CLI|SF CLI
      Salesforce DX|SFDX
      Salesforce Metadata|Metadados Salesforce
      Salesforce Integrations|Salesforce Integration|Integrações Salesforce|Integração com Salesforce
      Sales Cloud
      Service Cloud
      Experience Cloud
      Marketing Cloud|SFMC
      Field Service|FSL
      Data Cloud|Data 360
      Agentforce
      MuleSoft
      Revenue Cloud
      Salesforce CPQ|CPQ Salesforce
      Salesforce Industries|Vlocity
      CRM Analytics|Tableau CRM
      JavaScript|JS
      HTML|HTML5
      CSS|CSS3
      Java
      Ruby
      Ruby on Rails|Rails|RoR
      Python
      SQL
      PostgreSQL|Postgres
      MySQL
      Git
      GitHub
      REST APIs|REST API|API REST|APIs REST|RESTful APIs
      SOAP APIs|SOAP API|API SOAP|APIs SOAP
      JSON
      XML
      Docker
      Testes automatizados|Automated testing|Test automation|Automação de testes
      Testes unitários|Unit testing|Unit tests
      Orientação a objetos|Programação orientada a objetos|POO|OOP|Object oriented programming
      Modelagem de dados|Data modeling|Data modelling
      Integração de sistemas|System integration|Systems integration
      Metodologias ágeis|Agile|Scrum
      CI/CD|Continuous integration
      Backend|Back end
      APIs|API
      DevOps
      OmniStudio
      TypeScript
    TERMS
    NAMES = TERMS.each_with_object({}) { |row, map| row.each { |word| map[fold(word)] = row.first } }.freeze
    PATTERN = /\b(?:#{Regexp.union(NAMES.keys.sort_by { |key| -key.size })})\b/
    RELATED = {
      "Apex" => ["Backend", "Ruby on Rails", "Orientação a objetos", "Java"],
      "SOQL" => ["SQL"], "Lightning Web Components" => ["JavaScript"],
      "Apex Testing" => ["Testes automatizados", "Testes unitários"],
      "Custom Objects" => ["Modelagem de dados"], "Standard Objects" => ["Modelagem de dados"],
      "Salesforce Integrations" => ["REST APIs", "SOAP APIs", "APIs", "Integração de sistemas"],
      "Salesforce APIs" => ["REST APIs", "SOAP APIs", "APIs"]
    }.freeze

    def self.skills(text)
      fold(text).gsub(/\boracle apex\b/, " ").scan(PATTERN).map { |word| NAMES.fetch(word) }.uniq
    end
  end
end
