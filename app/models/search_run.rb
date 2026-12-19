class SearchRun < ApplicationRecord
  STATES = { "running" => "Em andamento", "done" => "Concluída", "partial" => "Concluída parcialmente",
    "failed" => "Falhou", "interrupted" => "Interrompida" }.freeze
  has_many :source_search_runs, dependent: :destroy
  validates :state, inclusion: { in: STATES.keys }
  def label = STATES.fetch(state)
end
