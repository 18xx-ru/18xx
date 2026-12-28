# frozen_string_literal: true

require_relative '../../../step/buy_sell_par_shares'

module Engine
  module Game
    module G22Mars
      module Step
        class BuySellParShares < Engine::Step::BuySellParShares
          def get_par_prices(entity, _corp)
            @game.stock_market.par_prices.select { |price| price.price <= available_cash(entity) }
          end

          def process_par(action)
            unless get_par_prices(action.entity, action.corporation).include?(action.share_price)
              raise GameError, 'Invalid starting price'
            end

            super
            @game.take_charter_card!(action.corporation)
            @game.graph.clear_graph_for_all
          end

          def can_buy?(entity, bundle)
            return false if !bundle || ![bundle.corporation, @game.share_pool].include?(bundle.owner)
            return false if !bundle.shares.one? || bundle.partial? || bundle.share_price

            super
          end

          def can_buy_any_from_ipo?(entity)
            @game.corporations.any? { |c| c.ipoed && can_buy_shares?(entity, c.ipo_shares) }
          end

          def can_buy_multiple?(entity, corporation, owner)
            @round.current_actions.count { |a| a.is_a?(Action::BuyShares) } < 2 && super
          end

          def process_buy_shares(action)
            raise GameError, 'Must buy the CEO share first' unless action.bundle.corporation.ipoed
            raise GameError, 'Invalid purchase' if action.swap || action.purchase_for || action.borrow_from

            super
          end

          def can_dump?(entity, bundle)
            @game.can_dump?(entity, bundle)
          end

          def process_sell_shares(action)
            raise GameError, 'Invalid sale' if action.swap || action.bundle.share_price || action.bundle.partial?

            super
          end
        end
      end
    end
  end
end
