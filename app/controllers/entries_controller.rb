class EntriesController < ProfileAreaController
  before_action :require_confirmation, only: :destroy
  before_action :set_collection

  def create
    persist(@collection.klass.new(profile: @profile))
  end

  def update
    persist(@collection.find(params[:id]))
  end

  def destroy
    record = @collection.find(params[:id])
    Profile.transaction do
      record.destroy!
      record.skill.destroy! if record.is_a?(ProfileSkill)
    end
    saved("Registro excluído.")
  end

  private

  def set_collection
    @tab = params[:tab].to_s
    raise ActiveRecord::RecordNotFound unless ProfilesHelper::ENTRIES.key?(@tab)
    @collection = @profile.public_send(@tab)
  end

  def persist(record)
    @entry = record
    values = params.require(:entry).permit(*ProfilesHelper::ENTRIES.fetch(@tab).keys).to_h
    Profile.transaction do
      @profile.save! if @profile.new_record?
      if record.is_a?(ProfileSkill)
        skill = record.skill || Skill.new
        skill.name = values.delete("name")
        record.origin = "manual" if skill.name_changed?
        skill.save!
        record.skill = skill
      end
      record.update!(values)
    end
    saved("Registro salvo.")
  end
end
