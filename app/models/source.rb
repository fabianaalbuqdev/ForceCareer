class Source < ApplicationRecord
  BOARDS = { "ciandt" => "CI&T", "swile" => "Swile", "smarsh" => "Smarsh",
    "beyondmenu" => "Beyond Menu", "jobandtalent" => "Job&Talent", "TrilogyFederal" => "Trilogy Federal",
    "firemon" => "FireMon", "patchmypc" => "Patch My PC" }.freeze
  FEEDS = { "jobicy" => "Jobicy", "remotive" => "Remotive" }.freeze
  NAMES = BOARDS.merge(FEEDS).merge("manual" => "Cadastro manual").freeze
  IDENTIFIER = /\A[a-zA-Z0-9][a-zA-Z0-9_-]{0,63}\z/

  has_many :opportunity_sources, dependent: :restrict_with_error
  has_many :source_search_runs, dependent: :restrict_with_error
  scope :automated, -> { where.not(key: "manual") }
  scope :verified, -> { automated.where(key: NAMES.keys).or(automated.where.not(succeeded_at: nil)) }
  validates :key, format: { with: IDENTIFIER }, uniqueness: { case_sensitive: false }
  validates :display_name, length: { in: 2..80 }, format: { with: /\A[[:alnum:] &.,'()+_-]+\z/ },
    unless: -> { NAMES.key?(key) }

  def self.configure!
    NAMES.each_key { |key| find_or_create_by!(key: key) }
  end

  def self.names
    NAMES.merge(where.not(display_name: nil).pluck(:key, :display_name).to_h)
  end

  def name = NAMES.fetch(key, display_name)
  def lever? = key != "manual" && !FEEDS.key?(key)
  def board_url = lever? ? "https://jobs.lever.co/#{key}" : "https://#{key}.com/"
  def interval = key == "remotive" ? 6.hours : 1.minute

  def verified_board? = NAMES.key?(key) || succeeded_at.present?

  def verify_board!
    raise Opportunities::Provider::Failure, "Aguarde antes de validar novamente." if retry_at&.future?
    update!(attempted_at: Time.current, retry_at: interval.from_now)
    begin
      provider.fetch(key)
      update!(succeeded_at: Time.current, error: nil)
    rescue Opportunities::Provider::Failure => failure
      update!(error: failure.message, retry_at: [retry_at, failure.retry_at].compact.max)
      raise
    end
  end

  def provider
    case key
    when "jobicy" then Opportunities::Jobicy.new
    when "remotive" then Opportunities::Remotive.new
    else Opportunities::Lever.new(self)
    end
  end
end
