module ApplicationsHelper
  def resume_choices(resumes)
    resumes.map { |r| ["v#{r.version} · #{r.document.filename} · #{Resume::STATES[r.state]}", r.id] }
  end

  def queue_label(entry, state)
    { "pending" => "Aguardando informações", "unavailable" => "Indisponível",
      "preparing" => "Aguardando revisão" }[state] || entry.label(state.delete_prefix("education_"))
  end
end
