# frozen_string_literal: true

require_relative '../../../step/route'

module Engine
  module Game
    module G18Scan
      module Step
        class DestinationRun < Engine::Step::Route
          def round_state
            { destinations: [] }
          end

          def description
            'Destination bonus run'
          end

          def active_entities
            @round.destinations.take(1)
          end

          def actions(entity)
            return [] if !entity || entity != current_entity
            return ['choose'] if @place_token

            super
          end

          def choice_name
            "Place a free station in #{@game.destination(current_entity).location_name}?"
          end

          def choices
            { 'place' => 'Place station', 'skip' => 'Skip' }
          end

          def process_choose(action)
            raise GameError, 'Invalid station choice' unless choices.key?(action.choice)

            @game.place_destination_token!(action.entity) if action.choice == 'place'
            @place_token = false
            finish_run if actions(current_entity).empty?
          end

          def process_run_routes(action)
            super
            finish_run
          end

          def start_runs
            while (minor = current_entity)
              @game.destination(minor).remove_assignment!(minor)
              @operated = minor.trains.select(&:operated)
              @operated.each { |train| train.operated = false }
              @place_token = @game.destination_token_available?(minor)
              return unless actions(minor).empty?

              pay_bonus
            end
          end

          def skip!
            pass!
          end

          private

          def finish_run
            pay_bonus
            unpass!
            start_runs
          end

          def pay_bonus
            minor = @round.destinations.shift
            half = (@game.routes_revenue(@round.routes) + @game.class::DESTINATION_BONUS) / 2
            @game.bank.spend(half, minor)
            @game.bank.spend(half, minor.owner)
            @log << "#{minor.name} and #{minor.owner.name} each receive #{@game.format_currency(half)} for the bonus run"
            @operated.each { |train| train.operated = true }
            @round.routes = []
          end
        end
      end
    end
  end
end
