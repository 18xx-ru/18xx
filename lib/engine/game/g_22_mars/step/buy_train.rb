# frozen_string_literal: true

require_relative '../../../step/buy_train'

module Engine
  module Game
    module G22Mars
      module Step
        class BuyTrain < Engine::Step::BuyTrain
          def actions(entity)
            return super if entity != current_entity || !must_buy_train?(entity)

            actions = ['buy_train']
            actions << 'sell_shares' if must_issue_before_ebuy?(entity)
            actions << 'bankrupt' if @game.can_go_bankrupt?(entity.owner, entity, self)
            actions
          end

          def can_buy_train?(entity = current_entity, _shell = nil)
            must_buy_train?(entity) || !buyable_trains(entity).empty?
          end

          def room?(entity, shell = nil)
            super || can_rust?(entity.trains)
          end

          def can_rust?(trains)
            train = @depot.min_depot_train
            train && trains.any? { |t| @game.rust?(t, train) }
          end

          def buyable_trains(entity)
            trains = []
            depot_train = @depot.min_depot_train
            funds = entity.cash
            funds += entity.owner.cash if president_may_contribute?(entity)
            trains << depot_train if depot_train && room?(entity) && funds >= depot_train.price
            return trains if entity.cash.zero?
            return trains if must_buy_train?(entity) && (@last_share_sold_price || @last_share_issued_price)

            room = @game.train_limit(entity) - entity.trains.size
            return trains unless room.positive?

            others = other_trains(entity)
            if must_buy_train?(entity)
              others.reject!(&:operated) if @depot.empty? && entity.cash == 1
              others.reject! { |t| t.operated && !can_rust?(entity.trains + [t]) } if room == 1
            end
            trains + others
          end

          def spend_minmax(entity, train)
            return [train.price, train.price] if train.from_depot?

            reserve = train.operated && @depot.empty? && must_buy_train?(entity)
            [1, reserve ? entity.cash - 1 : entity.cash]
          end

          def check_spend(action)
            train = action.train
            if action.exchange || (action.variant && action.variant != train.name) ||
               !buyable_trains(action.entity).include?(train)
              raise GameError, 'Train is not available'
            end
            if !action.price.is_a?(Integer) || (train.from_depot? && action.price != train.price)
              raise GameError, 'Pay the listed train price to the depot'
            end

            super
          end

          def must_issue_before_ebuy?(entity)
            !issuable_shares(entity).empty?
          end

          def president_may_contribute?(entity, _shell = nil)
            super && ebuy_president_can_contribute?(entity)
          end

          def can_ebuy_sell_shares?(entity)
            president_may_contribute?(entity) && entity.cash + entity.owner.cash < @depot.min_depot_price
          end

          def issue_corp_name(bundle)
            bundle.corporation.name
          end

          def can_sell?(entity, bundle)
            return false if bundle.partial? || bundle.share_price || entity != bundle.owner
            return issuable_shares(entity).include?(bundle) if entity == current_entity
            return false if entity != current_entity.owner || !can_ebuy_sell_shares?(current_entity)

            @game.can_dump?(entity, bundle) && super
          end

          def process_sell_shares(action)
            raise GameError, 'Cannot sell these shares' if action.swap || !can_sell?(action.entity, action.bundle)

            if action.entity == current_entity
              @last_share_issued_price = action.bundle.price_per_share
            else
              @last_share_sold_price = action.bundle.price_per_share
            end
            @game.sell_shares_and_change_price(action.bundle)
          end

          def process_bankrupt(action)
            @game.declare_bankrupt(action.entity.owner)
          end
        end
      end
    end
  end
end
