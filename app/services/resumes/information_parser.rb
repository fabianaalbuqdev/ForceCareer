module Resumes
  class InformationParser
    SECTIONS = {
      "Experiências" => /\A(?:experiências?(?: profissiona(?:l|is))?|histórico profissional|work experience)\z/i,
      "Formação acadêmica" => /\A(?:formação(?: acadêmica)?|educação|education)\z/i,
      "Certificações e conquistas" => /\A(?:certificações|certificados|conquistas|certifications)\z/i
    }.freeze
    TERMS = ["Salesforce Administration", "Lightning Web Components", "Salesforce Flow",
      "Data Cloud", "Data 360", "Sales Cloud", "Service Cloud", "Experience Cloud", "APIs REST",
      "Ruby on Rails", *%w[Apex LWC SOQL SOSL Agentforce Integrações JavaScript Git SQL Ruby]].freeze

    def self.call(text)
      values = {
        "full_name" => text[/^\s*Nome\s*:\s*([^\n]{2,100})/i, 1],
        "email" => text[/[\w.+-]+@[\w.-]+\.[a-z]{2,}/i],
        "phone" => text[/(?:\+55\s*)?\(?\d{2}\)?[ -]?\d{4,5}[- ]?\d{4}\b/],
        "summary" => text[/^ *Resumo(?: profissional)? *: *(.{1,500})/i, 1]
      }
      text.scan(%r{https?://[^\s<>"]{1,500}}i).each do |link|
        field = case link
        when %r{\Ahttps?://(?:www\.)?linkedin\.com/}i then "linkedin"
        when %r{\Ahttps?://github\.com/}i then "github"
        when %r{\Ahttps?://(?:www\.)?trailblazer\.me/}i then "trailblazer"
        end
        values[field] ||= link if field
      end
      values["skills"] = TERMS.select { |term| text.match?(/(?<![[:alnum:]])#{Regexp.escape(term)}(?![[:alnum:]])/i) }
      values["excerpts"] = excerpts(text)
      values.compact
    end

    # Keep employer, title and dates together instead of guessing their relationship.
    def self.excerpts(text)
      lines = text.lines.map(&:strip).reject(&:empty?)
      sections = {}
      lines.each_with_index do |line, index|
        header = line.delete_suffix(":")
        title = SECTIONS.find { |_, pattern| header.match?(pattern) }&.first
        next unless title && !sections.key?(title)
        excerpt = lines.slice(index + 1, 6).take_while do |item|
          SECTIONS.values.none? { |pattern| item.delete_suffix(":").match?(pattern) }
        end
        sections[title] = excerpt.join("\n").first(1200) if excerpt.any?
      end
      sections
    end
  end
end
