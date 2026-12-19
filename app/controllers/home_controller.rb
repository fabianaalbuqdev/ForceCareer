class HomeController < ApplicationController
  def index
    @profile = Profile.local
  end

  def preview
  end
end
