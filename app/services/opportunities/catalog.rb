require "digest"

module Opportunities
  class Catalog
    class Conflict < StandardError; end

    def self.write!(source, row, editing: nil)
      Opportunity.transaction do
        new(source, row.dup, editing).save!
      end
    end

    def initialize(source, data, editing)
      @source = source
      @manual = source.key == "manual"
      @editing = editing
      @links = data.extract!(:url, :apply_url, :external_id)
      @areas = data.delete(:areas)
      @data = data
    end

    # Require a long matching description and exactly one candidate on another board.
    def fingerprint
      values = @data.values_at(:organization, :title, :location, :description)
      return if @manual || values.any?(&:blank?) || values.last.length < 180
      Digest::SHA256.hexdigest(values.map { |v| v.unicode_normalize(:nfkc).downcase.squish }.to_json)
    end

    def save!
      canonical = Links.key(@links[:url])
      raise Conflict, "Use um link HTTPS público válido." unless canonical
      related = OpportunitySource.where(canonical: canonical)
      apply_key = Links.key(@links[:apply_url])
      if apply_key && URI.parse(apply_key).path.match?(%r{/[a-z0-9-]{12,}}i)
        related = related.or(OpportunitySource.where(apply_key: apply_key))
      end
      existing = if @editing
        @editing.opportunity_sources.find_by!(source: @source)
      elsif @links[:external_id]
        OpportunitySource.find_by(source: @source, external_id: @links[:external_id])
      end
      ids = (related.pluck(:opportunity_id) + [existing&.opportunity_id]).compact.uniq
      signature = fingerprint
      if signature && ids.empty?
        candidates = OpportunitySource.where(fingerprint: signature).distinct.limit(2).pluck(:opportunity_id)
        if candidates.one? && !OpportunitySource.exists?(source: @source, opportunity_id: candidates.first)
          ids = candidates
        end
      end
      raise Conflict, "Links apontam para registros diferentes." if ids.size > 1
      raise Conflict, "Este link já está no catálogo." if @manual && !@editing && ids.any?
      item = @editing || (ids.any? ? Opportunity.find(ids.first) : Opportunity.new(manual: @manual))
      occurrence = existing || item.opportunity_sources.find_by(source: @source, canonical: canonical)
      if occurrence && occurrence.external_id.present? && occurrence.external_id != @links[:external_id]
        raise Conflict, "Identificadores divergentes para o mesmo anúncio."
      end
      fresh = item.new_record?
      if @manual || !item.manual
        item.assign_attributes(@manual ? @data : @data.compact)
        item.levels = item.levels_was if !fresh && !@manual && item.levels.empty?
      end
      changed = item.has_changes_to_save? || !occurrence
      item.verified_at = Time.current unless @manual
      item.save!
      if @manual || !item.manual
        item.specialties = @areas.map { |name| Specialty.find_or_create_by!(name: name) }
      end
      occurrence ||= item.opportunity_sources.build(source: @source)
      occurrence.assign_attributes(@manual ? @links : @links.compact)
      changed ||= occurrence.changed?
      occurrence.fingerprint = signature
      occurrence.last_seen_at = Time.current
      occurrence.save!
      [item, fresh ? :added : (changed ? :updated_count : :duplicates)]
    end
  end
end
