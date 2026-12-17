# frozen_string_literal: true

require_relative '../../../step/token'

module Engine
  module Game
    module G22Mars
      module Step
        class Token < Engine::Step::Token
          def description
            'Place a Colony (M, T or C)'
          end

          def help
            'Miners and tourists add 10c, convicts add 20c. Match the other colonies in the cluster or place next to a home.'
          end

          def can_place_token?(entity)
            !@round.tokened && @game.token_graph_for_entity(entity).connected_nodes(entity).keys.any? do |city|
              city.city? && !selectable_token_choices(entity, city).empty?
            end
          end

          def available_hex(entity, hex)
            hex.tile.cities.any? { |city| !selectable_token_choices(entity, city).empty? }
          end

          def selectable_token_choices(entity, city)
            return [] unless @game.token_graph_for_entity(entity).connected_nodes(entity)[city]

            entity.tokens.filter_map.with_index do |token, index|
              next unless available_colony?(token, city)

              { token: token, index: index, cost: 0 }
            end
          end

          def available_token_slot?(entity, city, slot)
            open_slot?(city, slot) && !selectable_token_choices(entity, city).empty?
          end

          def process_place_token(action)
            entity = action.entity
            city = action.city
            token = action.token
            if (index = action.token_index)
              raise GameError, 'Choose an available colony' if !index.is_a?(Integer) || !(0...entity.tokens.size).cover?(index)

              token = entity.tokens[index]
            end
            raise GameError, 'Choose an available colony' if !token || token.corporation != entity
            raise GameError, 'This colony cannot be placed here' unless available_colony?(token, city)

            slot = action.slot
            raise GameError, 'Choose an open colony slot' if slot && !open_slot?(city, slot)

            action.token = token
            super
            @game.update_colony_logos(token)
            if slot && city.tokens[slot] != token
              city.delete_token!(token)
              city.tokens[slot] = token
            end
            @log << "#{entity.name} establishes a #{token.type} colony on #{city.hex.id}"
          end

          private

          def available_colony?(token, city)
            !token.used && %i[miner tourist convict].include?(token.type) && @game.colony_allowed?(token, city)
          end

          def open_slot?(city, slot)
            slot.is_a?(Integer) && (0...city.normal_slots).cover?(slot) && !city.tokens[slot] && !city.reservations[slot]
          end
        end
      end
    end
  end
end
