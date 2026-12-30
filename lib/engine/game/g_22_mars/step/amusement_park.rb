# frozen_string_literal: true

require_relative '../../../step/special_track'

module Engine
  module Game
    module G22Mars
      module Step
        class AmusementPark < Engine::Step::SpecialTrack
          def actions(entity)
            return [] if !entity.company? || entity.id != 'AAP' || entity.owner != current_entity || !abilities(entity)

            ACTIONS
          end

          def hex_neighbors(entity, hex)
            return if !hex.tile.towns.one? || !%i[white yellow].include?(hex.tile.color)

            corporation = entity.owner
            return if hex.tile.color == :yellow && !@game.reaches_track?(corporation, hex)

            @game.graph.connected_hexes(corporation)[hex]
          end

          def potential_tile_colors(_entity, _hex)
            [:green]
          end

          def process_lay_tile(action)
            if action.tile.name != 'AAP' || !@game.tiles.include?(action.tile)
              raise GameError, 'The Android Amusement Park tile is unavailable'
            end

            super
          end
        end
      end
    end
  end
end
