class Source < ApplicationRecord
  BOARDS = { "ciandt" => "CI&T", "swile" => "Swile" }.freeze
  NAMES = BOARDS.merge("manual" => "Cadastro manual").freeze
  has_many :opportunity_sources, dependent: :restrict_with_error
  has_many :source_search_runs, dependent: :restrict_with_error
  scope :automated, -> { where(key: BOARDS.keys) }
  validates :key, inclusion: { in: NAMES.keys }, uniqueness: true

  def self.configure!
    NAMES.each_key { |key| find_or_create_by!(key: key) }
  end

  def name = NAMES.fetch(key)
  def board_url = "https://jobs.lever.co/#{key}"
end
