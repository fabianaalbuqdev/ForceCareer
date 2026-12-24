require "net/http"
require "timeout"

module Opportunities
  class Provider
    attr_reader :limitation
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
      @limitation = nil
      Timeout.timeout(12) { listings(key) }
    rescue Timeout::Error
      raise Failure, "Tempo de consulta excedido"
    rescue JSON::ParserError, IndexError, TypeError, KeyError, NoMethodError, ArgumentError, EncodingError
      raise Failure, "Formato da resposta mudou"
    rescue SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError, Net::HTTPBadResponse
      raise Failure, "Conexão segura indisponível"
    end

    def get(path)
      host = self.class::HOST
      addresses = Addrinfo.getaddrinfo(host, 443, :INET, :STREAM).map(&:ip_address)
      raise Failure, "Destino bloqueado" if addresses.empty? || !addresses.all? { |ip| Links.public_ipv4?(ip) }
      http = Net::HTTP.new(host, 443, nil)
      http.ipaddr = addresses.first
      http.use_ssl = true
      http.verify_mode = OpenSSL::SSL::VERIFY_PEER
      http.verify_hostname = true
      http.open_timeout = 4
      http.read_timeout = 6
      http.max_retries = 0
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

    def parse(body)
      JSON.parse(body, max_nesting: 30)
    end
  end
end
