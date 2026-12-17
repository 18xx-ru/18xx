# frozen_string_literal: true

require_relative '../../../step/dividend'

module Engine
  module Game
    module G22Mars
      module Step
        class Dividend < Engine::Step::Dividend
          def dividend_types
            return [:payout] if total_revenue.positive? && current_entity.share_price.price == 35

            super
          end

          def process_dividend(action)
            raise GameError, 'Must pay out at 35c' unless dividend_types.include?(action.kind.to_sym)

            unused = action.entity.runnable_trains - routes.map(&:train)
            super
            unused.each { |train| train.operated = false }
          end

          def share_price_change(entity, revenue)
            if revenue.positive?
              if revenue >= 2 * entity.share_price.price
                { share_direction: :right, share_times: 2 }
              else
                { share_direction: :right, share_times: 1 }
              end
            else
              { share_direction: :left, share_times: 1 }
            end
          end
        end
      end
    end
  end
end
