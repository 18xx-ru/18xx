# frozen_string_literal: true

require_relative '../../../step/track'

module Engine
  module Game
    module G22Mars
      module Step
        class Track < Engine::Step::Track
          def available_hex(entity, hex)
            entity = Array(entity).first
            return if hex.tile.preprinted && hex.tile.color != :white
            return if @game.black_tile?(hex.tile) || !@game.mining_allowed?(entity, hex)

            unbuilt = entity.placed_tokens.select { |token| token.hex.tile.color == :white }
            return if !unbuilt.empty? && unbuilt.none? { |token| token.hex == hex }

            return if hex.tile.color != :white && !reaches_track?(entity, hex)

            super
          end

          def potential_tile_colors(entity, hex)
            colors = super
            next_color = Tile::COLORS[Tile::COLORS.index(colors.last) + 1]
            colors << next_color if %i[green brown gray].include?(next_color) && infrastructure_push(entity)
            colors
          end

          def potential_tiles(entity, hex)
            super.reject { |tile| tile.name == 'AAP' }
          end

          def process_lay_tile(action)
            entity = action.entity
            hex = action.hex
            tile = action.tile
            raise GameError, "Cannot build on #{hex.id}" if !@game.loading && !available_hex(entity, hex)
            if tile.name == 'AAP' || !potential_tile_colors(entity, hex).include?(tile.color) || !@game.tiles.include?(tile)
              raise GameError, "Tile #{tile.name} is unavailable"
            end

            early_upgrade = !@game.phase.tiles.include?(tile.color)
            lay_tile_action(action)
            if early_upgrade
              @log << "#{entity.name} uses Infrastructure Push"
              infrastructure_push(entity).close!
            end
            if (permit = @game.mining_permit(hex))
              @game.company_by_id(permit).revenue = 0
            end
            pass!
          end

          def city_sizes_maintained(hex, tile)
            mapping = hex.city_map_for(tile)
            return false unless mapping.values.uniq.size == mapping.size

            mapping.all? do |old, replacement|
              replacement.normal_slots >= old.tokens.compact.size + old.reservations.compact.size
            end
          end

          def update_token!(action, _entity, tile, old_tile)
            if @game.black_tile?(tile)
              @game.build_military_base!(tile.cities.first)
            elsif !old_tile.paths.empty? || tile.cities.size != 2
              return
            end

            return unless tile.cities.any? do |city|
              city.tokened? || !city.reservations.compact.empty? || (tile.cities.size > 1 && !city.extra_tokens.empty?)
            end

            @round.colony_hex = action.hex
          end

          private

          def reaches_track?(entity, hex)
            hex.tile.cities.any? { |city| city.tokened_by?(entity) } ||
              hex.tile.paths.any? { |path| @game.graph.connected_paths(entity)[path] }
          end

          def infrastructure_push(entity)
            entity.companies.find { |card| card.id == 'IP' }
          end
        end
      end
    end
  end
end
