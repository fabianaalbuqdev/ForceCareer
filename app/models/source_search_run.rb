class SourceSearchRun < ApplicationRecord
  belongs_to :source
  belongs_to :search_run
  validates :received, :relevant, :added, :updated_count, :duplicates, numericality: { greater_than_or_equal_to: 0 }
end
