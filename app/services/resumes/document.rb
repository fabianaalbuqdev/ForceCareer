require "zip"
require "nokogiri"
require "pdf/reader"

module Resumes
  class Document
    class Invalid < StandardError; end

    MAX_TEXT = 150_000
    MAX_EXPANSION = 24 * 1024 * 1024

    def self.read(data, format)
      raw = format == "pdf" ? pdf(data) : docx(data)
      text = raw.encode("UTF-8", invalid: :replace, undef: :replace).delete("\0").strip
      raise Invalid if text.length > MAX_TEXT
      text.match?(/[[:alnum:]]/) ? text : ""
    end

    def self.pdf(data)
      raise Invalid unless data.start_with?("%PDF-") && data.rstrip.end_with?("%%EOF")
      raise Invalid if data.match?(%r{/(?:JavaScript|JS|Launch|EmbeddedFile|RichMedia|XFA|OpenAction|Encrypt)\b})
      reader = PDF::Reader.new(StringIO.new(data))
      raise Invalid unless reader.page_count.between?(1, 80)
      reader.pages.each_with_object(+"") do |page, result|
        result << page.text << "\n"
        raise Invalid if result.length > MAX_TEXT
      end
    rescue PDF::Reader::MalformedPDFError, PDF::Reader::EncryptedPDFError, ArgumentError, EOFError
      raise Invalid
    end

    def self.docx(data)
      raise Invalid unless data.start_with?("PK\x03\x04".b)
      parts = {}
      total = 0
      Zip::File.open_buffer(StringIO.new(data)) do |archive|
        raise Invalid if archive.size > 400
        archive.each do |entry|
          name = entry.name
          raise Invalid if entry.encrypted? || entry.symlink? || name.match?(%r{\\|:|\A/|\.\.|vba|activex|embeddings/|\.(exe|dll|bin|js|bat|cmd|ps1|vbs|com|msi|zip)\z}i)
          next if entry.directory?
          raise Invalid if entry.size > MAX_EXPANSION - total || entry.size > 200 * [entry.compressed_size, 1].max
          body = entry.get_input_stream.read(entry.size + 1).to_s
          total += body.bytesize
          raise Invalid if entry.size != body.bytesize || Zlib.crc32(body) != entry.crc || body.start_with?("MZ")
          next unless ["word/document.xml", "[Content_Types].xml"].include?(name)
          raise Invalid if body.include?("<!DOCTYPE") || body.include?("\0")
          parts[name] = Nokogiri::XML(body) { |config| config.strict.nonet }
        end
      end
      types = parts.fetch("[Content_Types].xml")
      raise Invalid if types.to_xml.match?(/macroenabled|vbaProject/i)
      mime = "application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"
      raise Invalid unless types.at_xpath("//*[local-name()='Override' and @PartName='/word/document.xml' and @ContentType='#{mime}']")
      doc = parts.fetch("word/document.xml")
      raise Invalid unless doc.root.name == "document" && doc.at_xpath("/*/*[local-name()='body']")
      doc.xpath("//*[local-name()='p']").map do |p|
        p.xpath(".//*[local-name()='t']").map(&:text).join
      end.join("\n")
    rescue Zip::Error, Nokogiri::XML::SyntaxError, KeyError, Zlib::Error, ArgumentError, EOFError
      raise Invalid
    end
  end
end
