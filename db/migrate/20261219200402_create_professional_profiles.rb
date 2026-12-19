class CreateProfessionalProfiles < ActiveRecord::Migration[8.1]
  def change
    create_table :profiles do |t|
      t.check_constraint "id = 1"
      t.string :full_name, :display_name, :email, :phone, :city, :region, :country, :headline
      t.string :linkedin, :github, :trailblazer, :portfolio, :other_link
      t.text :summary, :goal
      t.json :preferences, :sources, null: false, default: {}
      t.json :seniorities, null: false, default: []
      t.integer :last_version, null: false, default: 0
      t.timestamps
    end

    create_table :specialties do |t|
      t.string :name, null: false, index: { unique: true }
      t.timestamps
    end
    create_table :profile_specialties do |t|
      t.references :profile, null: false, foreign_key: true
      t.references :specialty, null: false, foreign_key: true
      t.index [:profile_id, :specialty_id], unique: true
      t.timestamps
    end

    create_table :skills do |t|
      t.string :name, :key, null: false
      t.index :key, unique: true
      t.timestamps
    end
    create_table :profile_skills do |t|
      t.references :profile, null: false, foreign_key: true
      t.references :skill, null: false, foreign_key: true
      t.string :origin, null: false, default: "manual"
      t.boolean :confirmed, :desired, null: false, default: false
      t.check_constraint "confirmed OR desired"
      t.index [:profile_id, :skill_id], unique: true
      t.timestamps
    end

    create_table :experiences do |t|
      t.references :profile, null: false, foreign_key: true
      t.string :company, :position, null: false
      t.string :contract, :technologies
      t.text :description
      t.boolean :current, null: false, default: false
      t.date :started_on, :ended_on
      t.check_constraint "ended_on >= started_on"
      t.check_constraint "NOT current OR ended_on IS NULL"
      t.timestamps
    end
    create_table :educations do |t|
      t.references :profile, null: false, foreign_key: true
      t.string :institution, :course, null: false
      t.string :level, :status
      t.text :description
      t.date :started_on, :ended_on
      t.check_constraint "ended_on >= started_on"
      t.timestamps
    end
    create_table :certifications do |t|
      t.references :profile, null: false, foreign_key: true
      t.string :name, :kind, null: false
      t.string :issuer, :credential, :verification_url
      t.date :issued_on, :expires_on
      t.check_constraint "expires_on >= issued_on"
      t.timestamps
    end
    create_table :resumes do |t|
      t.references :profile, null: false, foreign_key: true
      t.integer :version, null: false
      t.string :state, null: false
      t.boolean :is_default, null: false, default: false
      t.text :extracted_text, :reviewed_text
      t.json :suggestions, null: false, default: {}
      t.datetime :reviewed_at
      t.index [:profile_id, :version], unique: true
      t.index :profile_id, unique: true, where: "is_default = 1", name: "one_active_resume"
      t.check_constraint "version > 0 AND state IN ('failed','needs_review','reviewed')"
      t.check_constraint "NOT is_default OR state = 'reviewed'"
      t.timestamps
    end
  end
end
