require "net/http"
require "timeout"

module Opportunities
  class Lever
    HOST = "api.lever.co"
    MAX_BYTES = 4.megabytes
    LIMIT = 100
    class Failure < StandardError
      attr_reader :retry_at
      def initialize(message, retry_at = nil)
        @retry_at = retry_at
        super(message)
      end
    end

    def fetch(key)
      raise Failure, "Quadro não autorizado" unless Source::BOARDS.key?(key)
      Timeout.timeout(10) do
        rows = JSON.parse(request(key), max_nesting: 30)
        raise Failure, "Lista inválida" unless rows.is_a?(Array) && rows.size <= LIMIT
        rows.map { |row| convert(row, key) }
      end
    rescue Timeout::Error
      raise Failure, "Tempo de consulta excedido"
    rescue JSON::ParserError, TypeError, KeyError, NoMethodError, ArgumentError, EncodingError
      raise Failure, "Formato da resposta mudou"
    rescue SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError, Net::HTTPBadResponse
      raise Failure, "Conexão segura indisponível"
    end

    def request(key)
      addresses = Addrinfo.getaddrinfo(HOST, 443, :INET, :STREAM).map(&:ip_address)
      raise Failure, "Destino bloqueado" if addresses.empty? || !addresses.all? { |ip| Links.public_ipv4?(ip) }
      http = Net::HTTP.new(HOST, 443, nil)
      http.ipaddr = addresses.first
      http.use_ssl = true
      http.verify_mode = OpenSSL::SSL::VERIFY_PEER
      http.verify_hostname = true
      http.open_timeout = 4
      http.read_timeout = 6
      http.max_retries = 0
      path = "/v0/postings/#{key}?mode=json&limit=#{LIMIT}"
      get = Net::HTTP::Get.new(path, "Accept" => "application/json", "Accept-Encoding" => "identity")
      http.start { |client| client.request(get) { |response| return read_response(response) } }
    end

    def read_response(response)
      unless response.code == "200"
        reason = case response.code.to_i
        when 401, 403 then "Acesso negado"
        when 404 then "Quadro não encontrado"
        when 429 then "Limite de consultas atingido"
        when 300..399 then "Redirecionamento recusado"
        else "Fonte indisponível"
        end
        wait = response["Retry-After"].to_s
        retry_at = if wait.match?(/\A\d{1,9}\z/)
          wait.to_i.seconds.from_now
        else
          Time.httpdate(wait) rescue nil
        end
        raise Failure.new("#{reason} (HTTP #{response.code})", retry_at)
      end
      raise Failure, "Tipo de resposta inesperado" unless response.content_type == "application/json"
      data = +"".b
      response.read_body do |chunk|
        raise Failure, "Resposta acima de 4 MB" if data.bytesize + chunk.bytesize > MAX_BYTES
        data << chunk
      end
      data.force_encoding("UTF-8")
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
        title: row["text"], organization: Source::BOARDS.fetch(key), location: categories["location"],
        country: row["country"], contract: categories["commitment"], work_mode: row["workplaceType"],
        description: [row["descriptionPlain"], *sections.flatten, row["additionalPlain"]].compact.join("\n"),
        requirements: requirements.join("\n"), benefits: benefits.join("\n") }
    end
  end
end
