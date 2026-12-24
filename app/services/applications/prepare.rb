module Applications
  class Prepare
    LIMIT = 50
    class Invalid < StandardError; end
    attr_reader :created, :duplicates, :unavailable, :failed, :batch_key

    def initialize(profile)
      @profile = profile
      @created, @duplicates, @unavailable, @failed = [], [], [], []
      @batch_key = SecureRandom.uuid
    end

    def call(ids, resume_id)
      ids = Array(ids).map(&:to_s).uniq
      raise Invalid unless ids.size.between?(1, LIMIT) && ids.all? { |id| id.match?(/\A[1-9][0-9]{0,17}\z/) }
      @resume = @profile.resumes.find(resume_id) if resume_id.present?
      records = Opportunity.where(id: ids).includes(opportunity_sources: :source).index_by { |item| item.id.to_s }
      @profile.save! if @profile.new_record?
      ids.each { |id| prepare(records[id]) }
      self
    end

    private

    def prepare(item)
      return unavailable << nil unless item
      if (existing = duplicate(item))
        duplicates << existing
        return
      end
      origin = item.opportunity_sources.select { |s| Opportunities::Links.key(s.apply_url.presence || s.url) }
        .min_by { |s| [s.apply_url.present? ? 0 : 1, s.id] }
      return unavailable << item.id if !origin || %w[expired closed archived].include?(item.availability)
      entry = JobApplication.transaction(requires_new: true) do
        row = @profile.job_applications.create!(opportunity: item, opportunity_source: origin,
          resume: @resume, resume_version: @resume&.version, batch_key: batch_key)
        row.record!("Preparação local", origin: "system")
        row
      end
      created << entry
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
      existing = duplicate(item)
      existing ? duplicates << existing : failed << item.id
    end

    def duplicate(item)
      direct = @profile.job_applications.find_by(opportunity_id: item.id)
      return direct if direct
      links = item.opportunity_sources.flat_map do |origin|
        # A shared careers homepage is not a unique application URL.
        specific = origin.apply_key if origin.apply_key && URI.parse(origin.apply_key).path.match?(%r{/[a-z0-9-]{12,}}i)
        [origin.canonical, specific]
      end.compact_blank
      origins = OpportunitySource.where(canonical: links).or(OpportunitySource.where(apply_key: links))
      @profile.job_applications.find_by(opportunity_id: origins.select(:opportunity_id))
    end
  end
end
