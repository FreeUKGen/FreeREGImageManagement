# Signed links from FreeREG. FreeREG signs each link to the image server with the shared key
# (image_server_access) and an expiry time; the key itself is never in the link, so it cannot leak through logs,
# browser history or search indexes.
#
# The signature covers the action and every query value, so a link cannot be changed (another file, folder or
# action) or used after it expires. FreeREG has the same code in app/models/image_server_link.rb: keep them alike.
module SignedLink
  # FreeREG makes a link when the user clicks, with 10 minutes to run. Refuse anything that claims longer.
  LONGEST_LIFETIME = 1.hour

  def self.signature(secret, action, values)
    OpenSSL::HMAC.hexdigest('SHA256', secret, "#{action}?#{values.to_h { |k, v| [k.to_s, v.to_s] }.to_query}")
  end

  # values: the query values as received, including expires and sig
  def self.valid?(secret, action, values, now: Time.now)
    secret = secret.to_s
    sig = values['sig'].to_s
    return false if secret.empty? || sig.empty?

    expires = values['expires'].to_s
    return false unless expires.match?(/\A\d+\z/) && expires.to_i.between?(now.to_i, (now + LONGEST_LIFETIME).to_i)

    ActiveSupport::SecurityUtils.secure_compare(sig, signature(secret, action, values.except('sig')))
  end
end
