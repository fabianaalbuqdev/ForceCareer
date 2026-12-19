class ProfileAreaController < ApplicationController
  before_action :load_profile
  rescue_from ActiveRecord::RecordInvalid, with: :invalid_record
  rescue_from ActiveRecord::RecordNotUnique do
    redirect_to profile_path, alert: "Registro duplicado. Confira os dados antes de repetir."
  end

  private

  def load_profile
    return head(:forbidden) unless request.local?
    @profile = Profile.local
  end

  def invalid_record(error)
    flash.now[:alert] = error.record.errors.map(&:message).uniq.join(" ")
    render "profiles/show", status: :unprocessable_entity
  end

  def saved(message)
    redirect_to profile_path(tab: @tab), notice: message, status: :see_other
  end

  def require_confirmation
    head :unprocessable_entity unless params[:confirm] == "1"
  end
end
