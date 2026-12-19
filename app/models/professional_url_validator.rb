class ProfessionalUrlValidator < ActiveModel::EachValidator
  def validate_each(record, attribute, value)
    return if value.blank?
    uri = URI.parse(value) rescue nil
    unless uri.is_a?(URI::HTTP) && uri.host.present? && !uri.userinfo
      record.errors.add(attribute, "Use um endereço http ou https válido, sem credenciais.")
    end
  end
end
