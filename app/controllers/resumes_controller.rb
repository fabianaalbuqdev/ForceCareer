class ResumesController < ProfileAreaController
  before_action :require_confirmation, only: :destroy
  before_action :set_resume
  rescue_from Resumes::TextExtractor::Invalid do |error|
    redirect_to params[:home] == "1" ? root_path : profile_path(tab: "resumes"), alert: error.message, status: :see_other
  end
  rescue_from ActiveStorage::FileNotFoundError, ActiveStorage::IntegrityError do
    redirect_to profile_path(tab: "resumes"), alert: "Arquivo local indisponível. Envie outra versão."
  end

  def create
    @resume = Resume.receive!(@profile, params[:document])
    if params[:home] == "1"
      message = @resume.state == "failed" ? "Arquivo salvo sem texto legível. Você pode preencher manualmente." : "Currículo salvo. Revise as sugestões quando quiser."
      return redirect_to root_path(resume: @resume.id), notice: message, status: :see_other
    end
    saved("Versão #{@resume.version} armazenada. Confira o resultado da leitura.")
  end

  def review
    input = params.require(:review)
    selected = Array(input[:selected]) & Profile::FIELDS.keys
    fields = input.fetch(:fields, ActionController::Parameters.new).permit(*selected).to_h
    skills = input.fetch(:skills, ActionController::Parameters.new).permit(*Array(input[:accepted]).grep(/\A\d+\z/)).values
    @resume.review!(fields, skills.reject(&:blank?), input[:notes].to_s, input[:revision])
    saved("Revisão concluída. Somente os itens selecionados foram incorporados.")
  end

  def activate
    @resume.activate!
    saved("Versão ativa atualizada.")
  end

  def retry_read
    return head :conflict unless @resume.state == "failed"
    @resume.document.open do |file|
      text = Resumes::TextExtractor.extract(file, @resume.document.filename.extension.downcase)
      raise Resumes::TextExtractor::Invalid, "Falha na leitura. Tente o preenchimento manual." unless text
      @resume.with_lock do
        return head :conflict unless @resume.state == "failed"
        @resume.prepare(text)
        @resume.save!
      end
    end
    saved("Leitura concluída. Confira o estado da versão.")
  end

  def download
    return head :forbidden unless session[:profile_access]
    send_data @resume.document.download, filename: @resume.document.filename.to_s,
      type: "application/octet-stream", disposition: "attachment"
  end

  def destroy
    @resume.document.purge
    @resume.destroy!
    saved("Arquivo, textos e sugestões excluídos. Os dados já confirmados no perfil foram mantidos.")
  end

  private

  def set_resume
    @tab = "resumes"
    @resume = @profile.resumes.find(params[:id]) unless action_name == "create"
  end
end
