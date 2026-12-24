module Opportunities
  class RemoteFeed < Provider
    def listings(key)
      raise Failure, "Fonte desconhecida" unless "#{key}.com" == self.class::HOST
      payload = parse(get(self.class::PATH))
      rows = payload.fetch("jobs")
      if payload["success"] == false || !rows.is_a?(Array) || rows.size > LIMIT
        raise Failure, "Lista inválida"
      end
      @limitation = "Consulta limitada à primeira página." if payload["hasMore"] || rows.size == LIMIT
      rows.map do |row|
        id = row.fetch("id").to_s
        url = Links.key(row.fetch("url"))
        unless id.match?(/\A\d{1,20}\z/) && url&.start_with?("https://#{self.class::HOST}/#{self.class::PREFIX}")
          raise Failure, "Origem inesperada"
        end
        data = convert(row)
        raise Failure, "Título inválido" unless data[:title].is_a?(String) && data[:title].present?
        data.merge(external_id: id, url: url, work_mode: "remote")
      end
    end

    def date(value)
      Date.iso8601(value.first(10)) if value.present?
    end
  end
end
