module Opportunities
  class Lever < Provider
    HOST = "api.lever.co"

    def initialize(source = nil)
      @source = source
    end

    def listings(key)
      @name = @source&.name || Source::BOARDS[key]
      unless Source::IDENTIFIER.match?(key) && (@source ? @source.key == key && @source.lever? : Source::BOARDS.key?(key))
        raise Failure, "Quadro não autorizado"
      end
      rows = []
      2.times do |page|
        @offset = page * LIMIT
        batch = parse(request(key))
        raise Failure, "Lista inválida" unless batch.is_a?(Array) && batch.size <= LIMIT
        rows.concat(batch.map { |row| convert(row, key) })
        break if batch.size < LIMIT
        @limitation = "Limite de duas páginas atingido." if page == 1
      end
      rows.uniq { |row| row[:external_id] }
    end

    def request(key)
      get("/v0/postings/#{key}?mode=json&limit=#{LIMIT}&skip=#{@offset}")
    end

    def convert(row, key)
      raise Failure, "Registro inválido" unless row.is_a?(Hash) && row["text"].is_a?(String) && row["text"].present?
      id = row.fetch("id")
      raise Failure, "Identificador inválido" unless id.is_a?(String) && id.match?(/\A[a-zA-Z0-9-]{1,100}\z/)
      expected = "https://jobs.lever.co/#{key}/#{id}"
      raise Failure, "Link inesperado" unless Links.key(row.fetch("hostedUrl")) == expected
      categories = row.fetch("categories", {})
      raise Failure, "Categorias inválidas" unless categories.is_a?(Hash) && (row["lists"].nil? || row["lists"].is_a?(Array))
      sections = Array(row["lists"]).map { |entry| [entry.fetch("text"), entry.fetch("content")] }
      requirements = sections.select { |name, _| name.match?(/requisit|requirement|qualification/i) }.map(&:last)
      benefits = sections.select { |name, _| name.match?(/benef|perks/i) }.map(&:last)
      { external_id: id, url: expected, apply_url: (row["applyUrl"] if row["applyUrl"] == "#{expected}/apply"),
        title: row["text"], organization: @name, location: categories["location"],
        country: row["country"], contract: categories["commitment"], work_mode: row["workplaceType"],
        description: [row["descriptionPlain"], *sections.flatten, row["additionalPlain"]].compact.join("\n"),
        requirements: requirements.join("\n"), benefits: benefits.join("\n") }
    end
  end
end
