# frozen_string_literal: true

require 'rack/auth/basic'
require 'digest'
require 'openssl'

password = ENV.fetch('PREVIEW_PASSWORD')
raise 'Set a random preview password of at least 32 characters' if password.bytesize < 32

expected = Digest::SHA256.digest(password)
use Rack::Auth::Basic, 'Private 18xx preview' do |user, supplied|
  user == 'preview' && OpenSSL.fixed_length_secure_compare(expected, Digest::SHA256.digest(supplied))
end

inner, = Rack::Builder.parse_file('config.ru')
run inner
