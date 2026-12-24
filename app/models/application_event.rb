class ApplicationEvent < ApplicationRecord
  belongs_to :job_application
  validates :origin, inclusion: { in: %w[user system] }
  validates :note, length: { maximum: 4000 }
end
