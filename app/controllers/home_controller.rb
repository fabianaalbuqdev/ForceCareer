class HomeController < ApplicationController
  before_action { head :forbidden unless request.local? }

  def index
    @profile = Profile.local
    @last_run = SearchRun.last
    @defaults = Opportunities::Query.defaults(@profile)
    @groups = Opportunities::Query.groups_for(@defaults["category"])
    @boards = Source.automated.order(:key).to_a
    @versions = @profile.resumes.newest.with_attached_document.to_a
    @selected = @versions.find { |r| r.id.to_s == (params[:resume].presence || session[:analysis]).to_s } ||
      @versions.find(&:is_default?) || @versions.first
  end

  def settings
    @profile = Profile.local
    @tab = "preferences"
    @boards = Source.automated.order(:key)
    @history = SearchRun.order(id: :desc).includes(source_search_runs: :source).limit(20)
  end

  def preview
  end
end
