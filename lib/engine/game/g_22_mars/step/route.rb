# frozen_string_literal: true

require_relative '../../../step/route'

module Engine
  module Game
    module G22Mars
      module Step
        class Route < Engine::Step::Route
          def help
            'Run the highest revenue routes that shareholders can demonstrate. Click a numbered or lettered outpost to use it.'
          end

          def train_name(_entity, train)
            @game.train_purchase_name(train)
          end

          def process_run_routes(action)
            raise GameError, 'Run a train on an available route' if action.routes.empty?
            if [action.extra_revenue, action.subsidy].compact.any? { |amount| amount != 0 }
              raise GameError, 'No additional revenue is available'
            end

            trains = action.entity.runnable_trains
            raise GameError, 'Only unused trains may run' unless action.routes.all? { |route| trains.include?(route.train) }

            super
            @game.use_labor_transports!(action.entity, action.routes)
          end
        end
      end
    end
  end
end
