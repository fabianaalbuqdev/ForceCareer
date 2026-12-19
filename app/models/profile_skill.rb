class ProfileSkill < ApplicationRecord
  belongs_to :profile
  belongs_to :skill
  validate do
    errors.add(:base, "Escolha uma competência atual ou um objetivo de estudo.") unless confirmed || desired
  end

  def self.confirm_from!(profile, name, origin)
    skill = Skill.new(name: name)
    skill.valid?
    existing = profile.profile_skills.joins(:skill).find_by(skills: { key: skill.key })
    if existing
      existing.update!(confirmed: true, origin: origin) unless existing.confirmed?
    else
      skill.save!
      profile.profile_skills.create!(skill: skill, confirmed: true, origin: origin)
    end
  end
end
