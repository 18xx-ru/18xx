# frozen_string_literal: true

require_relative 'use_cards'

module Engine
  module Game
    module G22Mars
      module Step
        class RevoltCards < UseCards
          def description
            'Use Revolt Cards'
          end

          def pass_description
            'Done with revolt cards'
          end

          private

          def available?(card)
            card.revolt? && @game.revolt_happened?
          end
        end
      end
    end
  end
end
