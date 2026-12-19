class CreateOpportunityCatalog < ActiveRecord::Migration[8.1]
  def change
    create_table :sources do |t|
      t.string :key, null: false, index: { unique: true }
      t.boolean :enabled, null: false, default: false
      t.datetime :attempted_at, :succeeded_at, :retry_at
      t.string :error
      t.timestamps
    end

    create_table :opportunities do |t|
      t.string :title, :category, :evidence, null: false
      t.string :organization, :location, :country, :work_mode, :contract, :language, :compensation
      t.text :description, :requirements, :benefits, :notes
      t.json :levels, :technologies, null: false, default: []
      t.string :cost, null: false, default: "unknown"
      t.date :published_on, :deadline
      t.datetime :verified_at, :archived_at, :viewed_at
      t.boolean :manual, :saved, :permanent, :closed, null: false, default: false
      t.timestamps
      t.index [:category, :deadline]
      t.index [:saved, :created_at]
      t.index :verified_at
      t.index :published_on
      t.check_constraint "deadline IS NULL OR published_on IS NULL OR deadline >= published_on"
    end

    create_table :opportunity_specialties do |t|
      t.references :opportunity, null: false, foreign_key: true
      t.references :specialty, null: false, foreign_key: true
      t.index [:opportunity_id, :specialty_id], unique: true
    end

    create_table :opportunity_sources do |t|
      t.references :opportunity, null: false, foreign_key: true
      t.references :source, null: false, foreign_key: true
      t.string :external_id
      t.text :url, :canonical, null: false
      t.text :apply_url, :apply_key
      t.datetime :last_seen_at, null: false
      t.timestamps
      t.index [:source_id, :external_id], unique: true
      t.index [:source_id, :canonical], unique: true
      t.index :canonical
      t.index :apply_key
    end

    create_table :search_runs do |t|
      t.string :state, null: false
      t.datetime :finished_at
      t.json :filters, null: false, default: {}
      t.timestamps
      t.index :state, unique: true, where: "state = 'running'"
      t.index :created_at
    end

    create_table :source_search_runs do |t|
      t.references :source, null: false, foreign_key: true
      t.references :search_run, null: false, foreign_key: true
      t.integer :received, :relevant, :added, :updated_count, :duplicates, null: false, default: 0
      t.string :error
      t.timestamps
      t.index [:search_run_id, :source_id], unique: true
    end
  end
end
