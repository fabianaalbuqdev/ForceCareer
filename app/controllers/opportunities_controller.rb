class OpportunitiesController < ApplicationController
  before_action { head :forbidden unless request.local? }
  before_action :load_item, only: %i[show edit update destroy organize]
  before_action :require_manual, only: %i[edit update destroy]
  before_action :require_confirmation, only: %i[update destroy]
  rescue_from Opportunities::Search::Busy do |error|
    redirect_to opportunities_path(filters: filters), alert: error.message, status: :see_other
  end

  def index
    return redirect_to settings_path(section: "sources") if params[:sources]
    return redirect_to settings_path(section: "history") if params[:history]
    @learning = request.path == learning_path
    @path = @learning ? learning_path : opportunities_path
    @enabled = Source.automated.where(enabled: true).exists?
    @filters = params[:profile] == "1" ? Opportunities::Query.defaults(Profile.local) : filters
    if @learning
      @filters["category"] = Array(@filters["category"]) & Opportunity::EDUCATION.keys
      @filters.delete("category") if @filters["category"].empty?
    end
    @last_run = SearchRun.last
    scope = @learning ? Opportunity.learning : Opportunity.all
    items = Opportunities::Query.new(@filters).call(scope)
    @analysis = current_analysis
    @analysis&.analyze(items)
    @total = items.count
    if @total.zero?
      @source_counts = Source.verified.group(:enabled).count
      if @filters["levels"].present?
        @without_levels = Opportunities::Query.new(@filters.except("levels")).call(scope).count
      end
    end
    @pages = [(@total / 12.0).ceil, 1].max
    @page = params[:page].to_i.clamp(1, @pages)
    offset = (@page - 1) * 12
    if @analysis && %w[match education].include?(@filters["sort"])
      rows = items.select(:id, :category, :deadline, :archived_at, :closed, :verified_at, :published_on, :created_at, :cost)
      ids = @analysis.rank(rows, @filters["sort"]).slice(offset, 12).map(&:id)
      @items = Opportunity.where(id: ids).includes(opportunity_sources: :source).in_order_of(:id, ids)
    else
      @items = items.includes(opportunity_sources: :source).offset(offset).limit(12)
    end
    @pagination = { filters: @filters }
    @applications = JobApplication.where(profile_id: 1, opportunity_id: @items.map(&:id)).index_by(&:opportunity_id)
    @resumes = Profile.local.resumes.newest.with_attached_document.to_a
    @chosen_resume = @resumes.find { |r| r.id.to_s == session[:analysis].to_s } || @resumes.find(&:is_default?)
  end

  def search
    return search_from_home if params[:intent] == "home"
    unless params[:intent] == "collect"
      path = params[:learning] == "1" ? learning_path(filters: filters) : opportunities_path(filters: filters)
      return redirect_to path, status: :see_other
    end
    run = Opportunities::Search.new.call(Array(params[:boards]) & Source.automated.pluck(:key), filters)
    show_results(run, filters)
  end

  def register_source
    key = params[:identifier].to_s.strip
    source = Source.new(key: key, display_name: params[:company].to_s.squish)
    if params[:confirmed] != "1" || Source::NAMES.keys.any? { |code| code.casecmp?(key) } || !source.valid?
      return redirect_to settings_path(section: "sources"), alert: "Confira a empresa, o identificador único da Lever e a confirmação.", status: :see_other
    end
    source.verify_board!
    redirect_to settings_path(section: "sources"), notice: "Quadro validado. Ative quando desejar.", status: :see_other
  rescue Opportunities::Provider::Failure => error
    redirect_to settings_path(section: "sources"), alert: error.message, status: :see_other
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
    redirect_to settings_path(section: "sources"), alert: "Confira se o quadro já existe.", status: :see_other
  end

  def toggle_source
    if params[:activate_all] == "1"
      Source.verified.where(enabled: false).update_all(enabled: true)
      return redirect_to settings_path(section: "sources"), notice: "Fontes verificadas ativadas.", status: :see_other
    end
    source = Source.automated.find_by!(key: params[:key])
    if params[:enabled] == "1" && !source.verified_board?
      source.verify_board!
    end
    source.update!(enabled: params[:enabled] == "1")
    redirect_to settings_path(section: "sources"), notice: "Fonte atualizada.", status: :see_other
  rescue Opportunities::Provider::Failure => error
    redirect_to settings_path(section: "sources"), alert: error.message, status: :see_other
  end

  def show
    @chosen_resume = Profile.local.resumes.find_by(id: session[:analysis]) || Profile.local.active_resume
    @application = JobApplication.find_by(profile_id: 1, opportunity_id: @item.id)
    @analysis = current_analysis
    return unless @analysis
    @analysis.analyze(Opportunities::Query.new(Opportunities::Query.defaults(Profile.local)).call)
    @report = @analysis.compare(@item)
  end

  def new
    @item = Opportunity.new(category: params[:learning] ? "course" : "job")
    @links = {}
    render :form
  end

  def create
    @item = Opportunity.new(manual: true)
    save_manual
  end

  def edit
    @links = @item.opportunity_sources.joins(:source).find_by!(sources: { key: "manual" }).attributes
    render :form
  end

  def update
    save_manual
  end

  def destroy
    if JobApplication.exists?(opportunity_id: @item.id)
      return redirect_to @item, alert: "Há um processo registrado. Arquive a oportunidade para manter o histórico."
    end
    if @item.sources.where.not(key: "manual").exists?
      return redirect_to @item, alert: "Há outra fonte vinculada. Arquive a oportunidade para preservar a origem."
    end
    @item.destroy!
    redirect_to opportunities_path, notice: "Registro manual excluído.", status: :see_other
  end

  def organize
    case params[:operation]
    when "favorite" then @item.update!(saved: !@item.saved)
    when "view" then @item.update!(viewed_at: Time.current)
    when "archive"
      return head :unprocessable_entity unless params[:confirm] == "1"
      @item.update!(archived_at: @item.archived_at ? nil : Time.current)
    else return head :bad_request
    end
    if params[:list] == "1"
      options = { filters: filters, page: params[:page].to_i }
      redirect_to params[:learning] == "1" ? learning_path(options) : opportunities_path(options), status: :see_other
    else
      redirect_to @item, status: :see_other
    end
  end

  private

  def current_analysis
    choice = session[:analysis]
    return unless choice
    profile = Profile.local
    if choice != "profile"
      resume = profile.resumes.find_by(id: choice)
      unless resume
        @analysis_hint = "O currículo selecionado foi excluído. Selecione outra versão no Início."
        return
      end
    end
    candidate = Compatibility::Candidate.new(profile, resume)
    return Compatibility::Catalog.new(candidate) if candidate.available?
    @analysis_hint = "Envie um currículo com texto legível ou confirme competências em Meu currículo."
    nil
  end

  def search_from_home
    groups = Array(params[:groups]).uniq
    levels = Array(params[:seniorities]).uniq
    if groups.empty? || (groups - Opportunities::Query::GROUPS.keys).any? || (levels - Profile::LEVELS).any?
      return redirect_to root_path, alert: "Selecione pelo menos um tipo de oportunidade e confira os níveis.", status: :see_other
    end
    profile = Profile.local
    if params[:resume_id].present? && !profile.resumes.exists?(id: params[:resume_id])
      return redirect_to root_path, alert: "Essa versão não está mais disponível. Escolha outra.", status: :see_other
    end
    selected = Opportunities::Query.save_choices!(profile, levels, groups)
    session[:analysis] = params[:skip_analysis] == "1" ? nil : (params[:resume_id].presence || "profile")
    selected["sort"] = groups.include?("jobs") ? "match" : "education" if session[:analysis]
    if (params[:activate].present? || params[:activate_all] == "1") && !Source.automated.where(enabled: true).exists?
      eligible = Source.verified.pluck(:key)
      keys = params[:activate_all] == "1" ? eligible : Array(params[:activate]) & eligible
      Source.automated.where(key: keys).update_all(enabled: true)
    end
    keys = Source.automated.where(enabled: true).pluck(:key)
    if keys.empty?
      return redirect_to opportunities_path(filters: selected), notice: "Nenhuma fonte ativa. Exibindo somente o catálogo local.", status: :see_other
    end
    run = Opportunities::Search.new.call(keys, selected)
    show_results(run, selected)
  rescue Opportunities::Search::Busy => error
    redirect_to root_path, alert: error.message, status: :see_other
  end

  def show_results(run, selected)
    message = case run.state
    when "partial" then "Busca parcial. Os resultados das fontes disponíveis foram preservados."
    when "failed" then "Nenhuma fonte pôde ser atualizada. Consulte o histórico ou tente mais tarde."
    else "Pesquisa concluída. Confira os resultados do catálogo atualizado."
    end
    unless run.state == "failed"
      reports = run.source_search_runs.to_a
      message += " Anúncios recebidos: #{reports.sum(&:received)}. Relacionados a Salesforce: #{reports.sum(&:relevant)}. Novos no catálogo: #{reports.sum(&:added)}."
    end
    redirect_to opportunities_path(filters: selected), notice: message, status: :see_other
  end

  def load_item
    @item = Opportunity.find(params[:id])
  end

  def require_manual
    head :forbidden unless @item.manual
  end

  def require_confirmation
    head :unprocessable_entity unless params[:confirm] == "1"
  end

  def filters
    input = params.fetch(:filters, ActionController::Parameters.new)
    input.permit(*Opportunities::Query::SINGLE, Opportunities::Query::MULTI.index_with { [] }).to_h
      .transform_values { |v| v.is_a?(Array) ? v.compact_blank.first(30).map { |s| s.first(100) } : v.strip.first(120) }.compact_blank
  end

  def save_manual
    data = params.require(:opportunity).permit(:title, :category, :organization, :location, :country, :work_mode,
      :contract, :language, :description, :notes, :cost, :published_on, :deadline, :permanent, :closed,
      :benefits, :compensation, :requirements, :url, :apply_url, levels: []).to_h
    @links = data.extract!("url", "apply_url")
    data["levels"] = Array(data["levels"]).compact_blank
    %w[contract language work_mode].each { |key| data[key] = data[key].presence }
    @item.assign_attributes(data)
    if @item.permanent && @item.deadline
      raise Opportunities::Catalog::Conflict, "Escolha conteúdo permanente ou informe um prazo."
    end
    row = Opportunities::Normalizer.call(data.merge(@links), manual: true)
    raise Opportunities::Catalog::Conflict, "Indique a relação com Salesforce no título ou descreva uma atividade técnica específica." unless row
    item, = Opportunities::Catalog.write!(Source.find_by!(key: "manual"), row, editing: (@item if @item.persisted?))
    redirect_to item, notice: "Registro manual salvo. Disponibilidade não verificada.", status: :see_other
  rescue Opportunities::Catalog::Conflict, ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique, ArgumentError => error
    flash.now[:alert] = case error
    when Opportunities::Catalog::Conflict then error.message
    when ActiveRecord::RecordInvalid then error.record.errors.map(&:message).uniq.join(" ")
    else "Confira os dados e se o link já foi cadastrado."
    end
    render :form, status: :unprocessable_entity
  end
end
