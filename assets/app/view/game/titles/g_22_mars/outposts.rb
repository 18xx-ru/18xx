# frozen_string_literal: true

require 'view/game/runnable'
require 'view/game/part/track'
require 'view/game/titles/g_22_mars/alternative_region'

module View
  module Game
    module G22Mars
      class Outposts < Snabberb::Component
        MARGIN = 128

        include Lib::Settings
        include Runnable

        needs :routes
        needs :start_pos

        def self.draw_hex?(hex)
          !%i[gray red].include?(hex.original_tile.color)
        end

        def render
          frame = @game.hexes.select { |hex| !hex.ignore_for_axes && hex.original_tile.color == :gray }
          children = frame.map do |hex|
            x, y = Hex.coordinates(hex, @start_pos)
            track = h(Part::Track, tile: hex.tile, routes: @routes, region_use: Hash.new(0))
            h(:g, { attrs: { transform: "translate(#{x} #{y})", fill: 'none' } }, track.flatten)
          end
          children << h(AlternativeRegion, game: @game, routes: @routes, start_pos: @start_pos) if @game.reduced?
          @game.class::WRAP_EXITS.each do |label, ends|
            stop = @game.edge_stops.fetch("outpost-#{label}")
            indexes = ends.map do |_, edge|
              path = stop.hex.paths[stop.hex.invert(edge)].first
              @routes.index { |route| route.paths.include?(path) }
            end
            ends.each_with_index do |(id, edge), index|
              x, y = Hex.coordinates(@game.hex_by_id(id), @start_pos)
              route_index = indexes[index]
              paying = route_index && indexes.index(route_index) == index
              children << marker(x, y, edge, label, stop, route_index || indexes.compact.first, paying)
            end
          end
          h(:g, { attrs: { id: 'outposts' } }, children)
        end

        private

        def marker(x, y, edge, label, town, route_index, paying)
          angle = edge * Math::PI / 3
          dx = -Math.sin(angle)
          dy = Math.cos(angle)
          x += dx * 87
          y += dy * 87
          side = label.to_i.positive?
          ax = dx * (side ? 60 : 14)
          length = (edge % 3).zero? ? 46 : 86
          ay = dy * (side ? 24 : length)
          color = route_index ? route_prop(route_index, :color) : 'currentColor'
          fill = route_index ? 'black' : 'white'
          circle = { cx: ax, cy: ay, r: 19, stroke: color, 'stroke-width': route_index ? 6 : 2, fill: fill }
          shapes = [
            h(:title, "Outpost #{label} · #{@game.format_currency(town.max_revenue)}"),
            h(:path, attrs: { d: "M 0 0 L #{ax} #{ay}", stroke: color, 'stroke-width': 8 }),
            h(:circle, attrs: { cx: ax, cy: ay, r: 26, fill: 'transparent' }),
            h(:circle, attrs: circle),
            h(:text, { attrs: { x: ax, y: ay + 8, fill: route_index ? 'white' : 'black' } }, label),
          ]
          if paying
            bx = side ? ax + (dx * 58) : ax
            by = ay
            by += dy.negative? ? -42 : 42 unless side
            shapes << h(:text, { attrs: { x: bx, y: by + 8, fill: 'currentColor' } }, "+#{town.max_revenue}")
          end
          attrs = {
            transform: "translate(#{x} #{y})",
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
