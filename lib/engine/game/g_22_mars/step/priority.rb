# frozen_string_literal: true

require_relative '../../../step/base'
require_relative '../../../action/blind_bid'

module Engine
  module Game
    module G22Mars
      module Step
        class Priority < Engine::Step::Base
          def setup
            @bids ||= {}
          end

          def active?
            @bids.size < entities.size
          end

          def actions(entity)
            entity == current_entity ? ['blind_bid'] : []
          end

          def description
            'Bid for Priority'
          end

          def hide_corporations?
            true
          end

          def blind_choices(entity)
            [entity]
          end

          def blind_label(entity)
            "#{entity.name} bids for priority"
          end

          def blind_max(entity)
            entity.cash
          end

          def sealed_bid_ids
            @bids.values.map(&:id)
          end

          def process_blind_bid(action)
            player = action.entity
            bid = action.bids&.first
            if !bid.is_a?(Integer) || action.bids.size != 1 || !bid.between?(0, blind_max(player))
              raise GameError, 'Choose a single bid between zero and your available cash'
            end

            @bids[player] = action
            @log << "#{player.name} places a hidden bid for priority"
            @round.next_entity_index!
            @game.resolve_priority!(@bids.transform_values { |a| a.bids.first }) unless active?
          end
        end
      end
    end
  end
end
