# frozen_string_literal: true

require_relative '../../../step/base'
require_relative '../../../step/emergency_money'

module Engine
  module Game
    module G22Mars
      module Step
        class PayTaxes < Engine::Step::Base
          include Engine::Step::EmergencyMoney

          def round_state
            { taxes: {} }
          end

          def active?
            !@round.taxes.empty?
          end

          def actions(entity)
            return [] unless entity == current_entity

            can_sell = entity.shares_by_corporation.keys.any? do |corp|
              @game.bundles_for_corporation(entity, corp).any? { |bundle| can_sell?(entity, bundle) }
            end
            can_sell ? ['sell_shares'] : ['bankrupt']
          end

          def description
            "Sell Shares to Pay #{@game.format_currency(needed_cash(current_entity))} in Taxes"
          end

          def ipo_type(_entity); end

          def available_cash(entity)
            entity.cash
          end

          def needed_cash(entity)
            @round.taxes[entity]
          end

          def sellable_bundle?(bundle)
            return false if bundle.partial? || bundle.share_price

            @game.can_sell_ceo_share?(bundle) && @game.share_pool.fit_in_bank?(bundle)
          end

          def process_sell_shares(action)
            super
            @round.players_sold[action.entity][action.bundle.corporation] = :now
            @game.collect_taxes!
          end

          def bankruptcy_description(entity)
            "#{entity.name} cannot pay #{@game.format_currency(needed_cash(entity))} in taxes"
          end

          def process_bankrupt(action)
            @game.declare_bankrupt(action.entity)
            @round.taxes.delete(action.entity)
            entities.delete(action.entity)
            @game.collect_taxes!
          end
        end
      end
    end
  end
end
