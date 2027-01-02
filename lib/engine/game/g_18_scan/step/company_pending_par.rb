# frozen_string_literal: true

require_relative '../../../step/company_pending_par'

module Engine
  module Game
    module G18Scan
      module Step
        class CompanyPendingPar < Engine::Step::CompanyPendingPar
          def process_par(action)
            corporation = action.corporation
            share = @game.abilities(companies_pending_par.first, :shares).shares.first
            raise GameError, 'Invalid corporation' unless share.corporation == corporation

            prices = get_par_prices(action.entity, corporation)
            raise GameError, 'Invalid starting value' unless prices.include?(action.share_price)

            super

            @game.place_home_token(corporation) if corporation.floated?
          end

          def ipo_type(_entity)
            :par
          end
        end
      end
    end
  end
end
