require_relative '../db'
require 'message_bus'

listen "0.0.0.0:#{Integer(ENV.fetch('PORT'))}"
worker_processes 1
timeout 180
preload_app true
before_fork { DB.disconnect }
after_fork { MessageBus.after_fork }
