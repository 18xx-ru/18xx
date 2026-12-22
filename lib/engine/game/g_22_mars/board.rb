# frozen_string_literal: true

module Engine
  module Game
    module G22Mars
      module Board
        attr_reader :edge_stops

        COLONIES = %i[normal miner tourist convict].freeze

        def setup_board
          @corporations.each do |corporation|
            corporation.tokens.each_with_index do |token, index|
              next if index.zero?

              token.type = self.class::COLONIES[index]
            end
          end
        end

        def board_coordinates
          @board_coordinates ||= begin
            regions = self.class::REGIONS
            legacy_fixed_map = @optional_rules.include?(:fixed_map)
            order = legacy_fixed_map ? regions : regions.sort_by { rand }
            order = order.take(3) if reduced?
            coords = {}
            order.each_with_index do |region, index|
              center, *outer = regions[index]
              outer.rotate!(rand % 6) unless legacy_fixed_map
              coords.merge!(region.zip([center, *outer]).to_h)
            end
            coords
          end
        end

        def game_corporations
          super.filter_map do |corporation|
            next unless (home = board_coordinates[corporation[:coordinates]])

            corporation.merge(coordinates: home)
          end
        end

        def game_hexes
          white = {}
          super[:white].each do |(id), code|
            white[[board_coordinates[id]]] = code if board_coordinates[id]
          end
          hexes = { white: white, gray: super[:gray] }
          hexes[:red] = alternative_region if reduced?
          hexes
        end

        def alternative_region
          center, *outer = self.class::REGIONS.last
          stop = @optional_rules.include?(:olympus_mons) ? 'offboard=revenue:0' : 'town=revenue:10'
          paths = Tile::ALL_EDGES.map { |edge| "path=a:#{edge},b:_0,lanes:3" }
          region = { [center] => [stop, *paths].join(';') }
          outer.each_with_index do |id, edge|
            region[[id]] = [1, 0, -1].map.with_index do |offset, lane|
              "path=a:#{(edge + offset) % 6},b:#{Hex.invert(edge)},b_lane:3.#{lane}"
            end.join(';')
          end
          region
        end

        def location_name(coord)
          if reduced? && coord == self.class::REGIONS.last.first
            return @optional_rules.include?(:olympus_mons) ? 'Olympus Mons' : 'Red Desert'
          end

          super(board_coordinates.key(coord))
        end

        def connect_hexes
          super
          @edge_stops = {}
          self.class::WRAP_EXITS.each_with_index do |(label, ends), index|
            name = "outpost-#{label}"
            paths = ends.map { |_, edge| "path=a:#{Hex.invert(edge)},b:_0" }
            tile = Tile.from_code(name, :gray, ['town=revenue:10', *paths].join(';'), preprinted: true)
            outpost = Hex.new("Z#{index + 1}", layout: layout, tile: tile, location_name: name)
            outpost.ignore_for_axes = true
            ends.each { |id, edge| hex_by_id(id).connect_edge(edge, outpost) }
            @hexes << outpost
            @edge_stops[name] = tile.towns.first
          end
          update_cache(:hexes)
        end

        def mining_areas
          @mining_areas ||= self.class::MINES.transform_values { |id| board_coordinates[id] }.compact
        end

        def mining_permit(hex)
          mining_areas.key(hex.id)
        end

        def mining_allowed?(corporation, hex)
          permit = mining_permit(hex)
          !permit || corporation.companies.any? { |card| card.id == permit }
        end

        def graph_skip_paths(entity)
          blocked = {}
          mining_areas.each_value do |id|
            hex = hex_by_id(id)
            next if mining_allowed?(entity, hex)

            hex.tile.paths.each { |path| blocked[path] = true }
          end
          blocked
        end
      end
    end
  end
end
