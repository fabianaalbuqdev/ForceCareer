class ApplicationsController < ApplicationController
  before_action :load_profile
  rescue_from Applications::Review::Invalid do |error|
    redirect_to @entry ? application_path(@entry) : applications_path, alert: error.message, status: :see_other
  end
  rescue_from ActiveRecord::RecordInvalid, ActiveRecord::RecordNotFound, ActiveRecord::StaleObjectError,
    ActiveRecord::RecordNotUnique, Applications::Prepare::Invalid do
    redirect_to applications_path, alert: "Confira a seleção, os campos e a versão atual do registro.", status: :see_other
  end

  def index
    @duplicates = records.where(id: flash[:duplicates])
    @unavailable = Opportunity.where(id: flash[:unavailable])
    @failed = Opportunity.where(id: flash[:failed])
    %i[duplicates unavailable failed].each { |key| flash.delete(key) }
    @entries = records.order(updated_at: :desc)
    @entries = @entries.where(batch_key: params[:batch].to_s) if params[:batch].present?
    @groups = @entries.group_by { |entry| queue_state(entry) }
  end

  def show
    @entry = records.find(params[:id])
    @state = @review.state(@entry)
    @resumes = @profile.resumes.newest.with_attached_document
  end

  def create
    result = Applications::Prepare.new(@profile).call(params[:ids], params[:resume_id])
    rows = result.created + result.duplicates
    single = rows.first if Array(params[:ids]).one? && rows.one?
    path = single ? application_path(single) : applications_path(batch: result.created.any? ? result.batch_key : nil)
    unless single
      flash[:duplicates] = result.duplicates.map(&:id) if result.duplicates.any?
      flash[:unavailable] = result.unavailable.compact if result.unavailable.any?
      flash[:failed] = result.failed if result.failed.any?
    end
    redirect_to path, status: :see_other, notice: "Preparadas: #{result.created.size} · Já registradas: #{result.duplicates.size} · Indisponíveis: #{result.unavailable.size} · Falhas: #{result.failed.size}. Nenhum envio."
  end

  def review
    data = params.require(:entry).permit(:confirm, checks: {})
    raise Applications::Review::Invalid, "Confirme a revisão local." unless data[:confirm] == "1"
    checks = data.fetch(:checks, {}).to_h
    rows = records.where(id: checks.keys).to_a
    @review.confirm!(rows, checks)
    redirect_to rows.one? ? application_path(rows.first) : applications_path, status: :see_other,
      notice: "Revisão confirmada para #{rows.size}. Conclua cada envio no portal."
  end

  def update
    @entry = records.find(params[:id])
    data = params.require(:entry).permit(:revision, :resume_id, :mode, :question, :answer, :required_answer,
      :recruiter, :next_step, :interview_at, :test_due_on, :note, :status, :confirm)
    Applications::Progress.new(@entry, @review).call(params[:operation], data)
    redirect_to application_path(@entry), status: :see_other, notice: "Registro local atualizado."
  end

  def answers
    data = params.require(:entry).permit(:label, :body, :confirm)
    raise Applications::Review::Invalid, "Confirme o texto." unless data[:confirm] == "1"
    @profile.save! if @profile.new_record?
    answer = @profile.application_answers.find_or_initialize_by(label: data[:label])
    data[:body].blank? ? answer.destroy! : answer.update!(body: data[:body])
    redirect_to applications_path(anchor: "answers"), status: :see_other, notice: "Respostas atualizadas. Confira novamente as preparações."
  end

  private

  def queue_state(entry)
    state = @review.state(entry)
    %w[submitted waiting].include?(state) && entry.education? ? "education_#{state}" : state
  end

  def load_profile
    return head :forbidden unless request.local?
    @profile = Profile.local
    @review = Applications::Review.new(@profile)
    session[:profile_access] = true
  end

  def records
    @profile.job_applications.includes(:opportunity, opportunity_source: :source, resume: { document_attachment: :blob })
  end
end
