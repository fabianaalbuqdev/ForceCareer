# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_24_000100) do
  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "application_answers", force: :cascade do |t|
    t.integer "profile_id", null: false
    t.string "label", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["profile_id", "label"], name: "index_application_answers_on_profile_id_and_label", unique: true
    t.index ["profile_id"], name: "index_application_answers_on_profile_id"
  end

  create_table "application_events", force: :cascade do |t|
    t.integer "job_application_id", null: false
    t.string "status", null: false
    t.string "action", null: false
    t.string "origin", default: "user", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["job_application_id"], name: "index_application_events_on_job_application_id"
  end

  create_table "certifications", force: :cascade do |t|
    t.integer "profile_id", null: false
    t.string "name", null: false
    t.string "kind", null: false
    t.string "issuer"
    t.string "credential"
    t.string "verification_url"
    t.date "issued_on"
    t.date "expires_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["profile_id"], name: "index_certifications_on_profile_id"
    t.check_constraint "expires_on >= issued_on"
  end

  create_table "educations", force: :cascade do |t|
    t.integer "profile_id", null: false
    t.string "institution", null: false
    t.string "course", null: false
    t.string "level"
    t.string "status"
    t.text "description"
    t.date "started_on"
    t.date "ended_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["profile_id"], name: "index_educations_on_profile_id"
    t.check_constraint "ended_on >= started_on"
  end

  create_table "experiences", force: :cascade do |t|
    t.integer "profile_id", null: false
    t.string "company", null: false
    t.string "position", null: false
    t.string "contract"
    t.string "technologies"
    t.text "description"
    t.boolean "current", default: false, null: false
    t.date "started_on"
    t.date "ended_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["profile_id"], name: "index_experiences_on_profile_id"
    t.check_constraint "NOT current OR ended_on IS NULL"
    t.check_constraint "ended_on >= started_on"
  end

  create_table "job_applications", force: :cascade do |t|
    t.integer "profile_id", null: false
    t.integer "opportunity_id", null: false
    t.integer "opportunity_source_id", null: false
    t.integer "resume_id"
    t.integer "resume_version"
    t.string "batch_key", null: false
    t.string "status", default: "preparing", null: false
    t.string "mode", default: "assisted", null: false
    t.string "review_digest"
    t.datetime "reviewed_at"
    t.datetime "submitted_at"
    t.string "question"
    t.text "answer"
    t.boolean "required_answer", default: false, null: false
    t.string "recruiter"
    t.string "next_step"
    t.datetime "interview_at"
    t.date "test_due_on"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_key"], name: "index_job_applications_on_batch_key"
    t.index ["opportunity_id"], name: "index_job_applications_on_opportunity_id"
    t.index ["opportunity_source_id"], name: "index_job_applications_on_opportunity_source_id"
    t.index ["profile_id", "opportunity_id"], name: "index_job_applications_on_profile_id_and_opportunity_id", unique: true
    t.index ["profile_id"], name: "index_job_applications_on_profile_id"
    t.index ["resume_id"], name: "index_job_applications_on_resume_id"
    t.index ["status", "updated_at"], name: "index_job_applications_on_status_and_updated_at"
    t.check_constraint "mode IN ('manual','assisted')"
    t.check_constraint "status IN ('preparing','ready','failed','unknown','cancelled') OR submitted_at IS NOT NULL"
    t.check_constraint "status IN ('preparing','ready','failed','unknown','cancelled','submitted','waiting','review','test','hr','technical','final','offer','approved','rejected','closed','withdrawn','enrolled')"
  end

  create_table "opportunities", force: :cascade do |t|
    t.string "title", null: false
    t.string "category", null: false
    t.string "evidence", null: false
    t.string "organization"
    t.string "location"
    t.string "country"
    t.string "work_mode"
    t.string "contract"
    t.string "language"
    t.string "compensation"
    t.text "description"
    t.text "requirements"
    t.text "benefits"
    t.text "notes"
    t.json "levels", default: [], null: false
    t.json "technologies", default: [], null: false
    t.string "cost", default: "unknown", null: false
    t.date "published_on"
    t.date "deadline"
    t.datetime "verified_at"
    t.datetime "archived_at"
    t.datetime "viewed_at"
    t.boolean "manual", default: false, null: false
    t.boolean "saved", default: false, null: false
    t.boolean "permanent", default: false, null: false
    t.boolean "closed", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["category", "deadline"], name: "index_opportunities_on_category_and_deadline"
    t.index ["published_on"], name: "index_opportunities_on_published_on"
    t.index ["saved", "created_at"], name: "index_opportunities_on_saved_and_created_at"
    t.index ["verified_at"], name: "index_opportunities_on_verified_at"
    t.check_constraint "deadline IS NULL OR published_on IS NULL OR deadline >= published_on"
  end

  create_table "opportunity_sources", force: :cascade do |t|
    t.integer "opportunity_id", null: false
    t.integer "source_id", null: false
    t.string "external_id"
    t.text "url", null: false
    t.text "canonical", null: false
    t.text "apply_url"
    t.text "apply_key"
    t.datetime "last_seen_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "fingerprint"
    t.index ["apply_key"], name: "index_opportunity_sources_on_apply_key"
    t.index ["canonical"], name: "index_opportunity_sources_on_canonical"
    t.index ["fingerprint"], name: "index_opportunity_sources_on_fingerprint"
    t.index ["opportunity_id"], name: "index_opportunity_sources_on_opportunity_id"
    t.index ["source_id", "canonical"], name: "index_opportunity_sources_on_source_id_and_canonical", unique: true
    t.index ["source_id", "external_id"], name: "index_opportunity_sources_on_source_id_and_external_id", unique: true
    t.index ["source_id"], name: "index_opportunity_sources_on_source_id"
  end

  create_table "opportunity_specialties", force: :cascade do |t|
    t.integer "opportunity_id", null: false
    t.integer "specialty_id", null: false
    t.index ["opportunity_id", "specialty_id"], name: "idx_on_opportunity_id_specialty_id_b21e8a5c91", unique: true
    t.index ["opportunity_id"], name: "index_opportunity_specialties_on_opportunity_id"
    t.index ["specialty_id"], name: "index_opportunity_specialties_on_specialty_id"
  end

  create_table "profile_skills", force: :cascade do |t|
    t.integer "profile_id", null: false
    t.integer "skill_id", null: false
    t.string "origin", default: "manual", null: false
    t.boolean "confirmed", default: false, null: false
    t.boolean "desired", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["profile_id", "skill_id"], name: "index_profile_skills_on_profile_id_and_skill_id", unique: true
    t.index ["profile_id"], name: "index_profile_skills_on_profile_id"
    t.index ["skill_id"], name: "index_profile_skills_on_skill_id"
    t.check_constraint "confirmed OR desired"
  end

  create_table "profile_specialties", force: :cascade do |t|
    t.integer "profile_id", null: false
    t.integer "specialty_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["profile_id", "specialty_id"], name: "index_profile_specialties_on_profile_id_and_specialty_id", unique: true
    t.index ["profile_id"], name: "index_profile_specialties_on_profile_id"
    t.index ["specialty_id"], name: "index_profile_specialties_on_specialty_id"
  end

  create_table "profiles", force: :cascade do |t|
    t.string "full_name"
    t.string "display_name"
    t.string "email"
    t.string "phone"
    t.string "city"
    t.string "region"
    t.string "country"
    t.string "headline"
    t.string "linkedin"
    t.string "github"
    t.string "trailblazer"
    t.string "portfolio"
    t.string "other_link"
    t.text "summary"
    t.text "goal"
    t.json "preferences", default: {}, null: false
    t.json "sources", default: {}, null: false
    t.json "seniorities", default: [], null: false
    t.integer "last_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.check_constraint "id = 1"
  end

  create_table "resumes", force: :cascade do |t|
    t.integer "profile_id", null: false
    t.integer "version", null: false
    t.string "state", null: false
    t.boolean "is_default", default: false, null: false
    t.text "extracted_text"
    t.text "reviewed_text"
    t.json "suggestions", default: {}, null: false
    t.datetime "reviewed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["profile_id", "version"], name: "index_resumes_on_profile_id_and_version", unique: true
    t.index ["profile_id"], name: "index_resumes_on_profile_id"
    t.index ["profile_id"], name: "one_active_resume", unique: true, where: "is_default = 1"
    t.check_constraint "NOT is_default OR state = 'reviewed'"
    t.check_constraint "version > 0 AND state IN ('failed','needs_review','reviewed')"
  end

  create_table "search_runs", force: :cascade do |t|
    t.string "state", null: false
    t.datetime "finished_at"
    t.json "filters", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_search_runs_on_created_at"
    t.index ["state"], name: "index_search_runs_on_state", unique: true, where: "state = 'running'"
  end

  create_table "skills", force: :cascade do |t|
    t.string "name", null: false
    t.string "key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_skills_on_key", unique: true
  end

  create_table "source_search_runs", force: :cascade do |t|
    t.integer "source_id", null: false
    t.integer "search_run_id", null: false
    t.integer "received", default: 0, null: false
    t.integer "relevant", default: 0, null: false
    t.integer "added", default: 0, null: false
    t.integer "updated_count", default: 0, null: false
    t.integer "duplicates", default: 0, null: false
    t.string "error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "limitation"
    t.index ["search_run_id", "source_id"], name: "index_source_search_runs_on_search_run_id_and_source_id", unique: true
    t.index ["search_run_id"], name: "index_source_search_runs_on_search_run_id"
    t.index ["source_id"], name: "index_source_search_runs_on_source_id"
  end

  create_table "sources", force: :cascade do |t|
    t.string "key", null: false
    t.boolean "enabled", default: false, null: false
    t.datetime "attempted_at"
    t.datetime "succeeded_at"
    t.datetime "retry_at"
    t.string "error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "display_name"
    t.index ["key"], name: "index_sources_on_key", unique: true
  end

  create_table "specialties", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_specialties_on_name", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "application_answers", "profiles"
  add_foreign_key "application_events", "job_applications"
  add_foreign_key "certifications", "profiles"
  add_foreign_key "educations", "profiles"
  add_foreign_key "experiences", "profiles"
  add_foreign_key "job_applications", "opportunities"
  add_foreign_key "job_applications", "opportunity_sources"
  add_foreign_key "job_applications", "profiles"
  add_foreign_key "job_applications", "resumes", on_delete: :nullify
  add_foreign_key "opportunity_sources", "opportunities"
  add_foreign_key "opportunity_sources", "sources"
  add_foreign_key "opportunity_specialties", "opportunities"
  add_foreign_key "opportunity_specialties", "specialties"
  add_foreign_key "profile_skills", "profiles"
  add_foreign_key "profile_skills", "skills"
  add_foreign_key "profile_specialties", "profiles"
  add_foreign_key "profile_specialties", "specialties"
  add_foreign_key "resumes", "profiles"
  add_foreign_key "source_search_runs", "search_runs"
  add_foreign_key "source_search_runs", "sources"
end
