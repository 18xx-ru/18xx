# frozen_string_literal: true

require_relative '../../../step/issue_shares'

module Engine
  module Game
    module G22Mars
      module Step
        class TradeShares < Engine::Step::IssueShares
          def setup
            @issued = 0
            @sold = false
          end

          def description
            'Sell Shares or Buy One Share'
          end

          def pass_description
            @sold ? 'Done (Shares)' : 'Skip (Shares)'
          end

          def issue_text(_entity)
            'Sell'
          end

          def redeem_text(_entity)
            'Buy'
          end

          def issue_corp_name(bundle)
            name = bundle.corporation.name
            return name if bundle.owner == current_entity

            "#{name} from #{bundle.owner.share_pool? ? 'Market' : 'Treasury'}"
          end

          def issuable_shares(entity)
            limit = entity.owner.percent_of(entity) - @issued
            super.select { |bundle| bundle.corporation != entity || bundle.percent <= limit }
          end

          def redeemable_shares(entity)
            return [] if @sold

            @game.operating_order.flat_map do |corp|
              next [] if corp != entity && !entity.shares_of(corp).empty?
              next [] if corp.share_price.price > entity.cash

              shares = [@game.share_pool.shares_of(corp).first]
              shares << corp.ipo_shares.first unless corp == entity
              shares.compact.map(&:to_bundle)
            end
          end

          def process_sell_shares(action)
            bundle = action.bundle
            raise GameError, 'Cannot sell these shares' unless issuable_shares(action.entity).include?(bundle)

            @issued += bundle.percent if bundle.corporation == action.entity
            @sold = true
            @game.sell_shares_and_change_price(bundle)
          end

          def process_buy_shares(action)
            raise GameError, 'Cannot buy this share' unless redeemable_shares(action.entity).include?(action.bundle)

            super
          end
        end
      end
    end
  end
end
