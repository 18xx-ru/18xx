# frozen_string_literal: true

require_relative '../../../step/buy_train'

module Engine
  module Game
    module G22Mars
      module Step
        class BuyTrain < Engine::Step::BuyTrain
          def actions(entity)
            return super if entity != current_entity || !must_buy_train?(entity)

            ['buy_train']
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
            trains << depot_train if depot_train && room?(entity) && funds >= depot_train.price
            return trains if entity.cash.zero?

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

        end
      end
    end
  end
end
