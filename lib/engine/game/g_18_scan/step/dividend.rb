# frozen_string_literal: true

require_relative '../../../step/dividend'
require_relative '../../../step/minor_half_pay'

module Engine
  module Game
    module G18Scan
      module Step
        class Dividend < Engine::Step::Dividend
          include Engine::Step::MinorHalfPay

          def process_dividend(action)
            revenue = @game.routes_revenue(routes)
            entity = action.entity

            super

            return if !entity.minor? || revenue.positive?

            @game.bank.spend(@game.class::MINOR_SUBSIDY, entity.owner)

            @log << "#{entity.owner.name} receives subsidy of #{@game.format_currency(@game.class::MINOR_SUBSIDY)}"
          end

          def holder_for_corporation(entity)
            entity
          end
        end
      end
    end
  end
end
