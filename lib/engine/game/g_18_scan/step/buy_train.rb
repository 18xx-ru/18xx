# frozen_string_literal: true

require_relative '../../../step/buy_train'

module Engine
  module Game
    module G18Scan
      module Step
        class BuyTrain < Engine::Step::BuyTrain
          def setup
            super
            @bank_types = []
          end

          def can_entity_buy_train?(_entity)
            true
          end

          def can_ebuy_sell_shares?(entity)
            must_buy_train?(entity) && entity.cash < @depot.min_depot_price
          end

          def bank_train?(train)
            # The second 5 and 5E move to the pool when the first is bought (8.1).
            return false if %w[5 5E].include?(train.sym) && @game.phase.available?(train.sym)

            @depot.upcoming.include?(train)
          end

          def buyable_trains(entity)
            super.reject do |train|
              train.from_depot? ? @bank_types.include?(train.sym) && bank_train?(train) : !train.owner.owned_by_player?
            end
          end

          def must_pay_face_value?(train, entity, price)
            train.from_depot? ? price != train.price : super
          end

          def buyable_train_variants(train, entity)
            return super if !train.from_depot? || can_ebuy_sell_shares?(entity)

            super.select { |variant| variant[:price] <= entity.cash }
          end

          def spend_minmax(entity, train)
            return super if train.from_depot? || (must_buy_train?(entity) && entity.cash.zero? && !@last_share_sold_price)

            [1, entity.cash]
          end

          def process_buy_train(action)
            raise GameError, 'Train unavailable' unless buyable_trains(action.entity).include?(action.train)

            raise GameError, 'Invalid train type' if action.variant && !action.train.variants.key?(action.variant)

            bank_train = bank_train?(action.train)
            super
            action.train.remove_variants!
            @bank_types << action.train.sym if bank_train
            pass! if buyable_trains(action.entity).empty?
          end
        end
      end
    end
  end
end
