class ProfilesController < ProfileAreaController
  before_action :require_confirmation, only: :destroy

  def show
    @tab = params[:tab].to_s
    @tab = "overview" unless ProfilesHelper::TABS.key?(@tab)
    session[:profile_access] = true
    if @tab == "overview"
      @current = @profile.active_resume || @profile.resumes.newest.first
    end
  end

  def update
    if params[:tab] == "preferences"
      @tab = "preferences"
      save_preferences
      return redirect_to settings_path(section: "preferences"), notice: "Preferências salvas.", status: :see_other if params[:settings]
    else
      @tab = "details"
      values = params.require(:profile).permit(*Profile::FIELDS.keys).to_h.transform_values { |v| v.to_s.strip }
      @profile.save_fields!(values)
    end
    saved("Perfil salvo neste computador.")
  end

  def destroy
    if @profile.resumes.exists?
      return redirect_to profile_path(tab: "resumes"), alert: "Exclua cada versão do currículo antes de apagar o perfil."
    end
    Profile.transaction do
      skills = @profile.skills.to_a
      @profile.destroy! if @profile.persisted?
      skills.each(&:destroy!)
    end
    session.delete(:analysis)
    saved("Perfil e dados profissionais excluídos.")
  end

  private

  def save_preferences
    input = params.fetch(:preferences, ActionController::Parameters.new)
    selected = input.permit(*Profile::DECLARATIONS, *Profile::LOCATION, Profile::CHOICES.keys.index_with { [] }).to_h
    @profile.preferences = selected.reject { |_, v| v.blank? }
    @profile.seniorities = Array(params[:seniorities]).uniq
    names = Array(params[:specialties]) & Specialty::GROUPS.values.flatten
    Profile.transaction do
      @profile.save!
      @profile.specialties = names.map { |name| Specialty.find_or_create_by!(name: name) }
    end
  end
end
