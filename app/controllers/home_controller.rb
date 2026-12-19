class HomeController < ApplicationController
  def index
    @profile = Profile.local
    @last_run = SearchRun.last
    @catalog = Opportunity.visible
    @recent = @catalog.order(created_at: :desc).limit(3)
    @learning = @catalog.learning.order(created_at: :desc).limit(3)
    @active_sources = Source.automated.where(enabled: true).count
  end

  def preview
  end
end
