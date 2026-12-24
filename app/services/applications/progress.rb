module Applications
  class Progress
    def initialize(entry, review)
      @entry, @review = entry, review
    end

    def call(operation, data)
      @entry.with_lock do
        raise Review::Invalid, "O registro mudou. Confira o histórico." unless data[:revision].to_s == @entry.lock_version.to_s
        action = case operation
        when "edit" then edit(data)
        when "note" then note(data)
        when "change" then change(data)
        else raise Review::Invalid, "Ação inválida."
        end
        @entry.touch unless @entry.changed?
        @entry.save!
        @entry.record!(action, note: data[:note].presence)
      end
    end

    private

    def edit(data)
      raise Review::Invalid, "Preparação bloqueada." unless @entry.editable?
      if data.key?(:resume_id)
        resume = @entry.profile.resumes.find(data[:resume_id]) if data[:resume_id].present?
        @entry.assign_attributes(resume: resume, resume_version: resume&.version)
      end
      @entry.assign_attributes(data.slice(:question, :answer, :required_answer, :mode))
      @entry.assign_attributes(status: "preparing", review_digest: nil, reviewed_at: nil)
      "Dados de preparação alterados"
    end

    def note(data)
      @entry.assign_attributes(data.slice(:recruiter, :next_step, :interview_at, :test_due_on))
      "Observações atualizadas"
    end

    def change(data)
      target = data[:status]
      state = @review.state(@entry)
      allowed = @entry.transitions(state)

      if target == "submitted" || target == "preparing" || @entry.status == "unknown"
        raise Review::Invalid, "Confirme a ação explicitamente." unless data[:confirm] == "1"
      end
      if @entry.status == "ready" && target != "cancelled" && state != "ready"
        raise Review::Invalid, "A revisão perdeu a validade. Confira os dados novamente."
      end
      raise Review::Invalid, "Transição indisponível." unless allowed.include?(target)
      if target == "submitted"
        @entry.submitted_at = Time.current
      elsif target == "preparing"
        @entry.assign_attributes(reviewed_at: nil, review_digest: nil)
      end
      @entry.status = target
      @entry.label
    end
  end
end
