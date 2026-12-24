class CreateJobApplications < ActiveRecord::Migration[8.1]
  def change
    create_table :job_applications do |t|
      t.references :profile, null: false, foreign_key: true
      t.references :opportunity, null: false, foreign_key: true
      t.references :opportunity_source, null: false, foreign_key: true
      t.references :resume, foreign_key: { on_delete: :nullify }
      t.integer :resume_version
      t.string :batch_key, null: false, index: true
      t.string :status, null: false, default: "preparing"
      t.string :mode, null: false, default: "assisted"
      t.string :review_digest
      t.datetime :reviewed_at
      t.datetime :submitted_at
      t.string :question
      t.text :answer
      t.boolean :required_answer, default: false, null: false
      t.string :recruiter
      t.string :next_step
      t.datetime :interview_at
      t.date :test_due_on
      t.integer :lock_version, default: 0, null: false
      t.timestamps
      t.index [:profile_id, :opportunity_id], unique: true
      t.index [:status, :updated_at]
      t.check_constraint "mode IN ('manual','assisted')"
      t.check_constraint "status IN ('preparing','ready','failed','unknown','cancelled','submitted','waiting','review','test','hr','technical','final','offer','approved','rejected','closed','withdrawn','enrolled')"
      t.check_constraint "status IN ('preparing','ready','failed','unknown','cancelled') OR submitted_at IS NOT NULL"
    end

    create_table :application_events do |t|
      t.references :job_application, null: false, foreign_key: true
      t.string :status, null: false
      t.string :action, null: false
      t.string :origin, null: false, default: "user"
      t.text :note
      t.timestamps
    end

    create_table :application_answers do |t|
      t.references :profile, null: false, foreign_key: true
      t.string :label, null: false
      t.text :body, null: false
      t.timestamps
      t.index [:profile_id, :label], unique: true
    end
  end
end
