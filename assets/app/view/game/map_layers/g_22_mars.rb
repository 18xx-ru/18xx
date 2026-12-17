# frozen_string_literal: true

require 'view/game/runnable'
require 'view/game/part/track'

module View
  module Game
    module MapLayers
      class G22Mars < Snabberb::Component
        MARGIN = 160

        include Runnable

        needs :routes
        needs :start_pos

        def self.draw_hex?(hex)
          hex.original_tile.color != :gray
        end

        def render
          children = @game.hexes.reject { |hex| self.class.draw_hex?(hex) }.map do |hex|
            x, y = Hex.coordinates(hex, @start_pos)
            track = h(Part::Track, tile: hex.tile, routes: @routes, region_use: Hash.new(0))
            h(:g, { attrs: { transform: "translate(#{x} #{y})", fill: 'none' } }, track.flatten)
          end
          @game.class::WRAP_EXITS.each_key do |label|
            stop = @game.edge_stops.fetch("outpost-#{label}")
            active = @routes.any? { |route| route.visited_stops.include?(stop) }
            stop.ends.each_with_index do |(hex, edge), index|
              x, y = Hex.coordinates(hex, @start_pos)
              children << marker(x, y, edge, label, stop, active, index.zero?)
            end
          end
          h(:g, children)
        end

        def marker(x, y, edge, label, town, active, first)
          angle = edge * Math::PI / 3
          dx = -Math.sin(angle)
          dy = Math.cos(angle)
          x += dx * 87
          y += dy * 87
          length = active ? 134 : 28
          tip_x = dx * length
          tip_y = dy * length
          ax = (dx * (active ? 22 : 46)) - (active ? 28 : 0)
          ay = dy * (active ? 22 : 46)
          shapes = [h(:path, attrs: {
                        d: "M 0 0 L #{tip_x} #{tip_y}",
                        stroke: 'black',
                        'stroke-width': 9,
                        'stroke-dasharray': active ? '13 10' : 'none',
                      })]
          unless active
            bx = dx * 12
            by = dy * 12
            points = [[bx - (dy * 12), by + (dx * 12)], [tip_x, tip_y], [bx + (dy * 12), by - (dx * 12)]]
            shapes << h(:polygon, attrs: { points: points.map { |point| point.join(',') }.join(' ') })
          end
          shapes << h(:circle, attrs: {
                        cx: ax,
                        cy: ay,
                        r: 16,
                        fill: active ? 'black' : 'white',
                        stroke: 'black',
                        'stroke-width': 2,
                      })
          shapes << h(:text, {
                        attrs: {
                          x: ax,
                          y: ay + 8,
                          fill: active ? 'white' : 'black',
                          'text-anchor': 'middle',
                          'font-weight': 700,
                          'font-size': 22,
                        },
                      }, label)
          if active && first
            shapes << h(:circle, attrs: { cx: dx * 64, cy: dy * 64, r: 11, stroke: 'white', 'stroke-width': 4 })
            shapes << h(:text, { attrs: { x: (dx * 64) - 20, y: (dy * 64) + 7, 'text-anchor': 'end', 'font-size': 21 } }, '+10')
          end
          h(:g, { attrs: { transform: "translate(#{x} #{y})", fill: 'black' }, on: { click: -> { touch_node(town) } } }, shapes)
        end
      end
    end
  end
end
