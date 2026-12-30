# frozen_string_literal: true

module Engine
  module Game
    module G22Mars
      module Board
        CLUSTER_DIRECTIONS = %w[S SSW SW W NW NNW N NNE NE E SE SSE].freeze
        COLONIES = %i[normal miner tourist convict].freeze
        MILITARY_BASE_VALUES = [70, 30, 50].freeze
        MILITARY_BASE_COLORS = %w[green red yellow].freeze

        module RevoltingColony
          def blocks?(corporation)
            if corporation && !tokens.include?(nil) && tokens.any? { |token| token.type == :revolt }
              return !tokened_by?(corporation, types: [:convict])
            end

            super
          end
        end

        attr_reader :edge_stops

        def setup_board
          @edge_stops = @virtual_hexes.to_h { |hex| [hex.location_name, hex.tile.towns.first] }.compact
          @corporations.each do |corporation|
            corporation.tokens.each_with_index do |token, index|
              next if index.zero?

              token.type = self.class::COLONIES[index]
              update_colony_logos(token)
            end
          end
        end

        def update_colony_logos(token)
          prefix = "/logos/22Mars/colonies.svg##{token.corporation.id}-"
          suffix = '-map' if token.used
          token.logo = "#{prefix}#{token.type}#{suffix}"
          token.simple_logo = "#{prefix}#{token.type.to_s[0].upcase}#{suffix}"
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
              # As in 18ESP, skip the low bits of the seeded generator. Its lowest bit alternates.
              outer.rotate!((rand >> 12) % outer.size) unless legacy_fixed_map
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

          super(self.class::VIRTUAL_HEXES.key?(coord) ? coord : board_coordinates.key(coord))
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

        def black_tile?(tile)
          tile.color == :black
        end

        def black_revenue(corporation, city)
          slot = city.tokens.index { |t| t&.corporation == corporation }
          slot ? self.class::MILITARY_BASE_VALUES[slot] : city.max_revenue
        end

        def build_military_base!(city)
          city.tokens.compact.select { |token| token.type == :revolt }.each { |token| remove_colony!(token) }
          self.class::MILITARY_BASE_COLORS.each_with_index do |color, slot|
            city.slot_icons[slot] = Part::Icon.new("22Mars/#{color}", loc: :outside)
          end
        end

        def cluster_direction(city)
          edge = city.tile.preferred_city_town_edges[city]
          self.class::CLUSTER_DIRECTIONS[(edge * 2).to_i]
        end

        def colony_arrangements(tile)
          military = black_tile?(tile)
          positions = military ? %w[012 021 102 120 201 210] : %w[01 10]
          slots = if military
                    self.class::MILITARY_BASE_VALUES.map { |value| format_currency(value) }
                  else
                    tile.cities.map { |city| cluster_direction(city) }
                  end
          occupants = colony_slots(tile)
          positions.each_with_object({}) do |position, arrangements|
            labels = position.chars.filter_map.with_index do |idx, dest|
              token, reservation, extras = occupants[idx.to_i]
              ids = [token&.corporation&.id, reservation&.id]
              ids.concat(extras.map { |extra| extra.corporation.id }) unless military
              ids.compact!
              "#{ids.join(' + ')} to #{slots[dest]}" unless ids.empty?
            end
            label = labels.join(', ')
            arrangements[position] = label unless arrangements.value?(label)
          end
        end

        def colony_slots(tile)
          tile.cities.flat_map do |city|
            city.tokens.map.with_index { |token, slot| [token, city.reservations[slot], city.extra_tokens.dup] }
          end
        end

        def arrange_colonies!(tile, choice)
          occupants = colony_slots(tile)
          military = black_tile?(tile)
          tile.cities.each do |city|
            city.reservations.clear
            city.extra_tokens.clear unless military
          end
          choice.chars.each_with_index do |idx, dest|
            token, reservation, extras = occupants[idx.to_i]
            city = military ? tile.cities.first : tile.cities[dest]
            slot = military ? dest : 0
            city.tokens[slot] = token
            token&.place(city)
            city.reservations[slot] = reservation if reservation
            extras.each { |extra| city.exchange_token(extra, extra_slot: true) } unless military
          end
          @graph.clear_graph_for_all
        end

        def reaches_track?(entity, hex)
          hex.tile.cities.any? { |city| city.tokened_by?(entity) } ||
            hex.tile.paths.any? { |path| @graph.connected_paths(entity)[path] }
        end

        def upgrades_to?(from, to, special = false, selected_company: nil)
          return false if from.preprinted && from.color != :white
          return false if black_tile?(from)
          if black_tile?(to)
            return revolt_happened? && @phase.tiles.include?(:black) && from.cities.one? && from.paths_are_subset_of?(to.paths)
          end

          return false if from.color != :white && from.cities.any? { |city| revolting?(city) }

          if to.name == 'AAP'
            return false unless selected_company&.id == 'AAP'

            return from.towns.one? && %i[white yellow].include?(from.color) && from.paths_are_subset_of?(to.paths)
          end
          return false if from.name == 'AAP'

          super
        end

        def colony_allowed?(token, city)
          return false if revolting?(city) || city.available_slots.zero?
          return false if city.tile.cities.any? do |c|
                            c.tokens.any? do |t|
                              t && t != token && t.corporation == token.corporation
                            end
                          end
          return true if token.type == :normal

          city.tokens.compact.all? { |t| [:normal, :robot, token.type].include?(t.type) }
        end

        def revolt_colonies!
          @hexes.each do |hex|
            hex.tile.cities.each do |city|
              city.tokens.compact.each do |token|
                next unless token.type == :convict

                token.type = :revolt
                token.status = :flipped
                city.extend(RevoltingColony)
              end
            end
          end
          @corporations.each { |corp| corp.tokens.reject! { |token| !token.used && token.type == :convict } }
          @graph.clear_graph_for_all
        end

        def revolting?(city)
          city.tokens.any? { |token| token&.type == :revolt }
        end

        def update_tile_lists(tile, old_tile)
          super
          # After a first lay, either C-C cluster can receive the revolt token.
          tile.cities.each { |c| c.extend(RevoltingColony) } if old_tile.cities.any? { |city| revolting?(city) }
        end

        def blocked_by_revolt?(corporation)
          home = corporation.tokens.first.city
          return false if !home || home.hex.id != corporation.coordinates

          revolting?(home) && corporation.placed_tokens.none? { |t| %i[miner tourist].include?(t.type) }
        end
      end
    end
  end
end
