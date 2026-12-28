# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G22Mars
      module Step
        class ColonySlots < Engine::Step::Base
          ACTIONS = %w[choose].freeze

          def round_state
            { colony_hex: nil }
          end

          def active?
            !@round.colony_hex.nil?
          end

          def actions(entity)
            active? && entity == current_entity ? ACTIONS : []
          end

          def description
            'Arrange Colonies'
          end

          def choice_name
            "Arrange colonies on #{@round.colony_hex.id}"
          end

          def choices
            @game.colony_arrangements(@round.colony_hex.tile)
          end

          def process_choose(action)
            raise GameError, 'Invalid colony arrangement' unless choices.key?(action.choice)

            @log << "#{action.entity.name} arranges colonies on #{@round.colony_hex.id}: #{choices[action.choice]}"
            @game.arrange_colonies!(@round.colony_hex.tile, action.choice)
            @round.colony_hex = nil
          end
        end
      end
    end
  end
end
