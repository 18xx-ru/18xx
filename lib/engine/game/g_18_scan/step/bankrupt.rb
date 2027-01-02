# frozen_string_literal: true

require_relative '../../../step/bankrupt'

module Engine
  module Game
    module G18Scan
      module Step
        class Bankrupt < Engine::Step::Bankrupt
          def actions(entity)
            return [] if entity != current_entity || !@game.must_buy_train?(entity)
            return [] unless @round.active_step.is_a?(G18Scan::Step::BuyTrain)

            super
          end

          def process_bankrupt(action)
            corporation = action.entity
            player = corporation.owner
            raise GameError, 'A train is affordable' unless @game.can_go_bankrupt?(player, corporation)

            sell_bankrupt_shares(player, corporation)
            @game.bankrupt!(player, corporation)
            @round.recalculate_order
            @game.active_step.setup
            @game.active_step.pass! if corporation.receivership?
          end
        end
      end
    end
  end
end
