class ExpandOpportunitySources < ActiveRecord::Migration[8.1]
  def change
    add_column :sources, :display_name, :string
    add_column :source_search_runs, :limitation, :string
    add_column :opportunity_sources, :fingerprint, :string
    add_index :opportunity_sources, :fingerprint
  end
end
