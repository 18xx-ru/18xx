# frozen_string_literal: true

require 'view/game/runnable'
require 'view/game/part/track'

module View
  module Game
    class MarsFrame < Snabberb::Component
      include Runnable
      needs :hex
      needs :routes
      needs :start_pos

      def render
        x, y = Hex.coordinates(@hex, @start_pos)
        paths = @hex.tile.paths.select do |path|
          path.exits.size == 2 && path.exits.all? { |edge| @hex.neighbors[edge]&.original_tile&.color == :white }
        end
        children = []
        unless paths.empty?
          children << h(Part::Track, tile: @hex.tile, visible_paths: paths, region_use: Hash.new(0), routes: @routes)
        end
        @game.class::WRAP_EXITS.fetch(@hex.id, []).each_with_index do |(label, a, ea, b, eb), index|
          town = @hex.tile.towns[index]
          active = @routes.any? { |route| !route.paths_for(town.paths).empty? }
          [[a, ea], [b, eb]].each_with_index do |(id, edge), side|
            px, py = Hex.coordinates(@game.hex_by_id(id), @start_pos)
            children << marker(px - x, py - y, edge.to_i, label, town, active, side.zero?)
          end
        end
        h(:g, { key: @hex.id, attrs: { transform: "translate(#{x} #{y})" } }, children)
      end

      def marker(x, y, edge, label, town, active, first)
        angle = edge * Math::PI / 3
        dx = -Math.sin(angle)
        dy = Math.cos(angle)
        x += dx * 87
        y += dy * 87
        length = active ? 156 : 37
        tip_x = dx * length
        tip_y = dy * length
        ax = dx * (active ? 22 : 58) - (active ? 28 : 0)
        ay = dy * (active ? 22 : 58)
        shapes = [h(:path, attrs: { d: "M 0 0 L #{tip_x} #{tip_y}", stroke: 'black', 'stroke-width': 9,
                                    'stroke-dasharray': active ? '13 10' : 'none' })]
        unless active
          bx = dx * 19
          by = dy * 19
          shapes << h(:polygon, attrs: { points: "#{bx - dy * 12},#{by + dx * 12} #{tip_x},#{tip_y} #{bx + dy * 12},#{by - dx * 12}" })
        end
        shapes << h(:circle, attrs: { cx: ax, cy: ay, r: 16, fill: active ? 'black' : 'white', stroke: 'black',
                                      'stroke-width': 2 })
        shapes << h(:text, { attrs: { x: ax, y: ay + 8, fill: active ? 'white' : 'black', 'text-anchor': 'middle',
                                      'font-weight': 700, 'font-size': 22 } }, label)
        if active && first
          shapes << h(:circle, attrs: { cx: dx * 64, cy: dy * 64, r: 11, stroke: 'white', 'stroke-width': 4 })
          shapes << h(:text, { attrs: { x: dx * 64 - 20, y: dy * 64 + 7, 'text-anchor': 'end', 'font-size': 21 } }, '+10')
        end
        h(:g, { attrs: { transform: "translate(#{x} #{y})", fill: 'black' }, on: { click: -> { touch_node(town) } } }, shapes)
      end
    end
  end
end
