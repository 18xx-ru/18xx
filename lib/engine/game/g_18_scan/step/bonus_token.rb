# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G18Scan
      module Step
        class BonusToken < Engine::Step::Base
          def description
            'Buy bonus tokens'
          end

          def choice_name
            'Buy from the owner or the Pool'
          end

          def actions(entity)
            return [] if entity != current_entity || choices.empty?

            %w[choose pass]
          end

          def choices
            @game.class::TOKEN_PRICES.each_with_object({}) do |(id, price), options|
              next if current_entity.cash < price || current_entity.assigned?(id)
              next unless @game.bonus_token_available?(id)

              options[id] = "#{id} (#{@game.format_currency(price)})"
            end
          end

          def process_choose(action)
            raise GameError, 'Bonus token unavailable' unless choices.key?(action.choice)

            @game.buy_bonus_token!(action.entity, action.choice)
          end
        end
      end
    end
  end
end
