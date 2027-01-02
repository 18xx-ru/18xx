# frozen_string_literal: true

require_relative '../../../step/buy_sell_par_shares'

module Engine
  module Game
    module G18Scan
      module Step
        class BuySellParShares < Engine::Step::BuySellParShares
          def get_par_prices(entity, corp)
            return super unless corp == @game.sj

            super.select { |price| price == corp.par_price }
          end

          def process_par(action)
            prices = get_par_prices(action.entity, action.corporation)
            raise GameError, 'Invalid starting value' unless prices.include?(action.share_price)

            super
          end

          def can_buy_company?(player, company)
            return false unless super

            share = @game.abilities(company, :shares)&.shares&.first
            @game.num_certs(player) + (share ? 2 : 1) <= @game.cert_limit(player) &&
              (!share || share.corporation.holding_ok?(player, share.percent))
          end

          def process_buy_company(action)
            if !buyable_bank_owned_companies(action.entity).include?(action.company) || action.price != action.company.value
              raise GameError, 'Only companies in the Pool may be bought, at face value'
            end

            super
          end
        end
      end
    end
  end
end
