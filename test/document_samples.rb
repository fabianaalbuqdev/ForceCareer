require "zip"
require "stringio"

# Synthetic documents only. No external resources or real identities.
module DocumentSamples
  def pdf(text = "Apex")
    commands = "BT /F1 12 Tf 30 100 Td (#{text}) Tj ET"
    objects = [
      "<< /Type /Catalog /Pages 2 0 R >>",
      "<< /Type /Pages /Count 1 /Kids [3 0 R] >>",
      "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 200] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",
      "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
      "<< /Length #{commands.bytesize} >>\nstream\n#{commands}\nendstream"
    ]
    data = +"%PDF-1.4\n"
    offsets = objects.each_with_index.map do |obj, i|
      offset = data.bytesize
      data << "#{i + 1} 0 obj\n#{obj}\nendobj\n"
      offset
    end
    start = data.bytesize
    data << "xref\n0 6\n0000000000 65535 f \n"
    offsets.each { |n| data << format("%010d 00000 n \n", n) }
    data << "trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n#{start}\n%%EOF\n"
  end

  def docx(text = "Nome: Pessoa Fictícia\nficticio@example.invalid\nLWC e Apex Sênior", extra: nil)
    Zip::OutputStream.write_buffer do |zip|
      zip.put_next_entry("[Content_Types].xml")
      zip.write('<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>')
      zip.put_next_entry("word/document.xml")
      zip.write(%(<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body><w:p><w:r><w:t>#{text}</w:t></w:r></w:p></w:body></w:document>))
      if extra
        zip.put_next_entry(extra)
        zip.write("synthetic")
      end
    end.string
  end

  def upload(data, ext = "pdf")
    Rack::Test::UploadedFile.new(StringIO.new(data.b), Resumes::TextExtractor::TYPES.fetch(ext), true, original_filename: "synthetic.#{ext}")
  end
end
