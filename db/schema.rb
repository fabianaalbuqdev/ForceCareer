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

ActiveRecord::Schema[8.1].define(version: 2026_12_19_200402) do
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

  create_table "skills", force: :cascade do |t|
    t.string "name", null: false
    t.string "key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_skills_on_key", unique: true
  end

  create_table "specialties", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_specialties_on_name", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "certifications", "profiles"
  add_foreign_key "educations", "profiles"
  add_foreign_key "experiences", "profiles"
  add_foreign_key "profile_skills", "profiles"
  add_foreign_key "profile_skills", "skills"
  add_foreign_key "profile_specialties", "profiles"
  add_foreign_key "profile_specialties", "specialties"
  add_foreign_key "resumes", "profiles"
end
