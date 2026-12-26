# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G22Mars
      module Step
        class Revolt < Engine::Step::Base
          def skip!
            pass!
            corporation = current_entity
            return unless @game.blocked_by_revolt?(corporation)

            @log << "#{corporation.name} cannot operate due to the revolt"
            old_price = corporation.share_price
            @game.stock_market.move_left(corporation)
            @game.log_share_price(corporation, old_price)
            @round.steps.each(&:pass!)
            @round.clear_cache!
          end
        end
      end
    end
  end
end
