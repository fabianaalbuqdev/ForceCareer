class OpportunitiesController < ApplicationController
  before_action { head :forbidden unless request.local? }
  before_action :load_item, only: %i[show edit update destroy organize]
  before_action :require_manual, only: %i[edit update destroy]
  before_action :require_confirmation, only: %i[update destroy]
  rescue_from Opportunities::Search::Busy do |error|
    redirect_to opportunities_path(filters: filters), alert: error.message, status: :see_other
  end

  def index
    @learning = request.path == learning_path
    @path = @learning ? learning_path : opportunities_path
    @boards = Source.automated.order(:key)
    @filters = params[:profile] == "1" ? Opportunities::Query.defaults(Profile.local) : filters
    if @learning
      @filters["category"] = Array(@filters["category"]) & Opportunity::EDUCATION.keys
      @filters.delete("category") if @filters["category"].empty?
    end
    @history = SearchRun.order(id: :desc).includes(source_search_runs: :source).limit(20)
    scope = @learning ? Opportunity.learning : Opportunity.all
    items = Opportunities::Query.new(@filters).call(scope)
    @total = items.count
    @pages = [(@total / 12.0).ceil, 1].max
    @page = params[:page].to_i.clamp(1, @pages)
    @items = items.includes(:sources, :specialties).offset((@page - 1) * 12).limit(12)
    @pagination = { filters: @filters }
  end

  def search
    unless params[:intent] == "collect"
      path = params[:learning] == "1" ? learning_path(filters: filters) : opportunities_path(filters: filters)
      return redirect_to path, status: :see_other
    end
    run = Opportunities::Search.new.call(Array(params[:boards]) & Source::BOARDS.keys, filters)
    redirect_to opportunities_path(filters: filters, history: 1), notice: "Pesquisa · #{run.label}", status: :see_other
  end

  def toggle_source
    source = Source.automated.find_by!(key: params[:key])
    source.update!(enabled: params[:enabled] == "1")
    redirect_to opportunities_path(sources: 1, filters: filters), notice: "Fonte atualizada.", status: :see_other
  end

  def show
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
    redirect_to @item, status: :see_other
  end

  private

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
