# frozen_string_literal: true

require 'view/game/runnable'
require 'view/game/part/track'
require 'view/game/part/town_location'
require 'view/game/titles/g_22_mars/alternative_region'

module View
  module Game
    module G22Mars
      class Outposts < Snabberb::Component
        MARGIN = 128

        include Lib::Settings
        include Runnable
        include Part::TownLocation

        class HalfTrack < Part::Track
          needs :path
          needs :route_index
          needs :extension

          def render
            track = super
            return track unless @extension

            gauge = @path.track
            border = BORDER_PROPS[gauge]
            width = width_for_index(@path, @route_index, { @path => [@route_index] })
            track.unshift(h(:line, attrs: @extension.merge(stroke: border[:color], 'stroke-width': width + border[:width])))
            track << h(:line, attrs: @extension.merge(stroke: value_for_index(@route_index, :color, gauge),
                                                      'stroke-width': width,
                                                      'stroke-dasharray': value_for_index(@route_index, :dash, gauge)))
          end

          private

          def indexes_for(path)
            path == @path ? [@route_index] : []
          end
        end

        needs :routes
        needs :start_pos

        def self.draw_hex?(hex)
          !%i[gray red].include?(hex.original_tile.color)
        end

        def render
          board = @game.hexes.reject(&:ignore_for_axes)
          @top, @bottom = board.map(&:y).minmax
          frame = board.select { |hex| hex.original_tile.color == :gray }
          children = frame.map do |hex|
            x, y = Hex.coordinates(hex, @start_pos)
            track = h(Part::Track, tile: hex.tile, routes: @routes, region_use: Hash.new(0))
            h(:g, { attrs: { transform: "translate(#{x} #{y})", fill: 'none' } }, track.flatten)
          end
          children << h(AlternativeRegion, game: @game, routes: @routes, start_pos: @start_pos) if @game.reduced?
          @game.edge_stops.each do |name, town|
            label = name.delete_prefix('outpost-')
            indexes = town.paths.map { |path| @routes.index { |route| route.paths.include?(path) } }
            town.paths.each_with_index do |path, index|
              route_index = indexes[index]
              paying = route_index && indexes.index(route_index) == index
              children << marker(label, path, route_index, paying)
            end
          end
          h(:g, { attrs: { id: 'outposts' } }, children)
        end

        private

        def marker(label, path, route_index, paying)
          entry = path.exits.first
          hex = path.hex.neighbors.fetch(entry)
          dx, dy = Engine::Hex::DIRECTIONS[hex.layout].key(hex.invert(entry))
          x, y = Hex.coordinates(hex, [@start_pos[0] - dx, @start_pos[1] - dy])
          town = path.town
          tile = town.tile
          edges = normalized_edges(tile.preferred_city_town_edges[town], town.exits)
          _, ax, ay = town_position(tile, town, edges).first
          side = label.to_i.positive?
          unless side
            row = dy.negative? ? @top - 2 : @bottom + 2
            offset = (row - hex.y - dy) * Hex::LAYOUT[hex.layout].last
            inset = dy.negative? ? 18 : -18
            extension = { x1: ax, x2: ax, y1: ay + (dy.negative? ? 2 : -2), y2: offset + inset } unless offset.zero?
            ay = offset + inset
          end
          track = h(HalfTrack, tile: tile, routes: @routes, region_use: Hash.new(0), path: path,
                               route_index: route_index, extension: extension)
          color = route_index ? route_prop(route_index, :color) : 'currentColor'
          fill = route_index ? 'black' : 'white'
          circle = { cx: ax, cy: ay, r: 19, stroke: color, 'stroke-width': route_index ? 6 : 2, fill: fill }
          shapes = [
            h(:title, "Outpost #{label} · #{@game.format_currency(town.max_revenue)}"),
            *track.flatten,
            h(:circle, attrs: { cx: ax, cy: ay, r: 26, fill: 'transparent' }),
            h(:circle, attrs: circle),
            h(:text, { attrs: { x: ax, y: ay + 8, fill: route_index ? 'white' : 'black' } }, label),
          ]
          if paying
            route = @routes[route_index]
            stops = route.visited_stops
            revenue = @game.stop_revenues(route, stops)[stops.index(town)]
            bx = ax
            by = ay
            if side
              bx += dx * 52
            else
              by += dy.negative? ? -42 : 42
            end
            shapes << h(:text, { attrs: { x: bx, y: by + 8, fill: 'currentColor' } }, "+#{revenue}")
          end
          attrs = {
            transform: "translate(#{x} #{y})",
            fill: 'none',
            'text-anchor': 'middle',
            'font-size': 24,
            'font-weight': 700,
            cursor: @selected_route ? 'pointer' : 'default',
          }
          h(:g, { attrs: attrs, on: { click: -> { touch_node(town) } } }, shapes)
        end
      end
    end
  end
end
