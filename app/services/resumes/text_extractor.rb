module Resumes
  class TextExtractor
    class Invalid < StandardError; end
    TYPES = { "pdf" => "application/pdf", "docx" => "application/vnd.openxmlformats-officedocument.wordprocessingml.document" }.freeze
    LIMIT = Integer(ENV.fetch("RESUME_LIMIT_MB", 10)).clamp(1, 10) * 1_000_000

    def self.upload(file)
      raise Invalid, "Selecione um arquivo PDF ou DOCX." unless file.is_a?(ActionDispatch::Http::UploadedFile)
      ext = File.extname(file.original_filename).downcase.delete_prefix(".")
      raise Invalid, "Extensão ou tipo de arquivo incompatível." unless TYPES.key?(ext) && TYPES[ext] == file.content_type
      raise Invalid, "Arquivo vazio ou acima do limite permitido." unless file.size.between?(1, LIMIT)
      signature = ext == "pdf" ? "%PDF-" : "PK\x03\x04".b
      raise Invalid, "O conteúdo não corresponde ao formato informado." unless file.read(signature.bytesize) == signature
      file.rewind
      extract(file.tempfile, ext)
    end

    def self.extract(io, ext)
      Tempfile.create("resume-output", Rails.root.join("tmp"), binmode: true) do |out|
        pid = Process.spawn(RbConfig.ruby, Rails.root.join("script/read_resume.rb").to_s, ext,
          in: io, out: out, err: File::NULL, close_others: true)
        deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 15
        until (status = Process.waitpid2(pid, Process::WNOHANG))
          if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
            Process.kill("KILL", pid)
            Process.wait(pid)
            return nil
          end
          sleep 0.05
        end
        raise Invalid, "Documento inválido, protegido ou fora dos limites de segurança." if status.last.exitstatus == 2
        return nil unless status.last.success?
        out.rewind
        out.read.force_encoding("UTF-8")
      end
    ensure
      io.rewind
    end
  end
end
