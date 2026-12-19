class Resume < ApplicationRecord
  belongs_to :profile
  has_one_attached :document
  STATES = { "needs_review" => "Aguardando revisão", "reviewed" => "Revisado", "failed" => "Falha na leitura" }.freeze
  validates :state, inclusion: { in: STATES.keys }
  validates :reviewed_text, length: { maximum: 150_000 }
  validates :version, numericality: { greater_than: 0 }, uniqueness: { scope: :profile_id }
  scope :newest, -> { order(version: :desc) }

  def self.receive!(profile, upload)
    text = Resumes::TextExtractor.upload(upload)
    raise Resumes::TextExtractor::Invalid, "Leitura interrompida. Tente novamente ou preencha o perfil manualmente." if text.nil?
    transaction do
      profile.save! if profile.new_record?
      profile.with_lock do
        profile.increment!(:last_version)
        resume = profile.resumes.build(version: profile.last_version)
        resume.prepare(text)
        resume.document.attach(io: upload.tempfile, filename: upload.original_filename,
          content_type: upload.content_type, identify: false)
        resume.save!
        resume
      end
    end
  end

  def prepare(text)
    self.extracted_text = text
    self.suggestions = Resumes::InformationParser.call(text)
    self.state = text.present? ? "needs_review" : "failed"
  end

  def activate!
    raise ActiveRecord::RecordNotFound unless state == "reviewed"
    transaction do
      profile.resumes.where(is_default: true).update_all(is_default: false)
      update!(is_default: true)
    end
  end

  def review!(fields, skills, notes, revision)
    with_lock do
      raise ActiveRecord::RecordNotFound if state == "reviewed"
      profile.reload
      if fields.any? && revision != profile.updated_at.iso8601(6)
        errors.add(:base, "O perfil mudou desde a abertura desta página. Confira os valores atuais e confirme novamente.")
        raise ActiveRecord::RecordInvalid, self
      end
      extracted, manual = fields.partition { |key, _| suggestions[key].present? }.map(&:to_h)
      profile.save_fields!(extracted, source: "Currículo v#{version}")
      profile.save_fields!(manual)
      skills.each { |name| ProfileSkill.confirm_from!(profile, name, "Currículo v#{version}") }
      update!(state: "reviewed", reviewed_at: Time.current, reviewed_text: notes, suggestions: {})
      activate! unless profile.active_resume
    end
  end
end
