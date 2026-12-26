# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G22Mars
      module Step
        class UseCards < Engine::Step::Base
          def actions(entity)
            return [] if entity != current_entity || !entity.owner&.player?

            chooser = @round.steps.find { |s| s.is_a?(SpecialChoose) }
            cards = entity.companies + entity.owner.companies
            return [] unless cards.any? { |card| available?(card) && (card.id == 'AAP' || !chooser.choices_ability(card).empty?) }

            ['pass']
          end

          def description
            'Use or Assign Cards'
          end

          def pass_description
            'Finish operating'
          end

          def log_skip(_entity); end

          private

          def available?(card)
            !card.revolt? || !@game.revolt_happened?
          end
        end
      end
    end
  end
end
