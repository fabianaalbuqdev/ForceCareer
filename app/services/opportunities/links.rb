require "ipaddr"

module Opportunities
  module Links
    EXCLUDED = %w[0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12
      192.0.0.0/24 192.0.2.0/24 192.88.99.0/24 192.168.0.0/16 198.18.0.0/15 198.51.100.0/24
      203.0.113.0/24 224.0.0.0/3].map { |range| IPAddr.new(range) }.freeze

    def self.public_ipv4?(address)
      ip = IPAddr.new(address)
      ip.ipv4? && EXCLUDED.none? { |range| range.include?(ip) }
    rescue IPAddr::InvalidAddressError
      false
    end

    def self.key(value)
      return if value.blank? || value.length > 2048 || value.match?(/[\\\s]/)
      uri = URI.parse(value)
      return unless uri.is_a?(URI::HTTPS) && uri.port == 443 && !uri.userinfo
      host = uri.host.to_s.downcase
      return unless host.match?(/\A(?:[a-z0-9][a-z0-9-]*\.)+[a-z]{2,}\z/)
      return if host.match?(/\.(local|internal|localhost|lan|home|arpa)\z/)
      uri.host = host
      uri.path = "/" if uri.path.empty?
      query = URI.decode_www_form(uri.query.to_s)
      return if query.any? { |k, _| k.match?(/\A(access_token|token|password|api_key|signature|secret)\z/i) }
      query.reject! { |k, _| k.match?(/\A(utm_.*|gclid|fbclid|lever-source)\z/i) }
      uri.query = query.empty? ? nil : URI.encode_www_form(query)
      uri.to_s
    rescue URI::Error, ArgumentError
      nil
    end
  end
end
