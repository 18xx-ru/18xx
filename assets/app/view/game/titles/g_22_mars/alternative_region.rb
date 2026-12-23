# frozen_string_literal: true

require 'lib/hex'
require 'lib/settings'
require 'view/game/runnable'

module View
  module Game
    module G22Mars
      class AlternativeRegion < Snabberb::Component
        include Lib::Settings
        include Runnable

        needs :routes
        needs :start_pos

        def render
          center, *outer = @game.class::REGIONS.last.map { |id| @game.hex_by_id(id) }
          stop = center.tile.nodes.first
          cx, cy = Hex.coordinates(center, @start_pos)
          shapes = [terrain(0, 0)]
          entries = []
          active = []
          outer.each do |hex|
            x, y = Hex.coordinates(hex, @start_pos)
            x -= cx
            y -= cy
            shapes << terrain(x, y)
            hex.tile.paths.each do |path|
              edge = path.exits.find { |exit| hex.neighbors[exit] != center }
              index = @routes.index { |route| route.paths.include?(path) }
              color = index && route_prop(index, :color)
              entry = stop.offboard? ? arrow(x, y, edge, color) : track(x, y, edge, color)
              (index ? active : entries) << entry
            end
          end
          shapes.concat(entries).concat(active)
          shapes.concat(mountain) if stop.offboard?
          shapes.concat(label(center.location_name, @game.format_currency(stop.max_revenue), stop.offboard?))
          attrs = {
            id: 'alternative-region',
            transform: "translate(#{cx} #{cy})",
            cursor: @selected_route ? 'pointer' : 'default',
            'text-anchor': 'middle',
            'font-weight': 700,
          }
          h(:g, { attrs: attrs, on: { click: -> { touch_node(stop) } } }, shapes)
        end

        private

        def terrain(x, y)
          h(:polygon, attrs: {
              points: Lib::Hex::POINTS,
              transform: "translate(#{x} #{y})",
              fill: '#9a492b',
              stroke: '#9a492b',
            })
        end

        def arrow(x, y, edge, color)
          h(:path, attrs: {
              transform: "translate(#{x} #{y}) rotate(#{edge * 60})",
              d: color ? 'M -15 86 H 15 L 0 42 Z' : 'M -9 86 H 9 L 0 59 Z',
              fill: color || '#31170f',
              stroke: color ? 'white' : 'none',
              'stroke-width': 3,
            })
        end

        def track(x, y, edge, color)
          angle = edge * Math::PI / 3
          dx = -Math.sin(angle)
          dy = Math.cos(angle)
          d = "M #{x + (dx * 87)} #{y + (dy * 87)} Q #{x} #{y} 0 0"
          h(:path, attrs: { d: d, fill: 'none', stroke: color || '#ffe1c1', 'stroke-width': color ? 11 : 5 })
        end

        def mountain
          [
            h(:path, attrs: { d: 'M -150 5 L -38 -125 L 26 -49 L 65 -83 L 151 5 Z', fill: '#7c371f' }),
            h(:path, attrs: { d: 'M -150 5 L -38 -125 L -71 -30 L -40 -42 L -88 5 Z', fill: '#c96c40' }),
            h(:path, attrs: {
                d: 'M -150 5 L -38 -125 L 72 5 M 26 -49 L 65 -83 L 151 5 M -92 -62 L -64 -70 L -42 -49 L -20 -67 L 17 -60',
                fill: 'none',
                stroke: '#fff2dc',
                'stroke-width': 9,
                'stroke-linecap': 'round',
                'stroke-linejoin': 'round',
              }),
          ]
        end

        def label(name, revenue, terminal)
          y = terminal ? 56 : -6
          items = []
          unless terminal
            items << h(:rect, attrs: {
                         x: -95,
                         y: -46,
                         width: 190,
                         height: 92,
                         rx: 46,
                         fill: '#592918',
                         stroke: '#ffe1c1',
                         'stroke-width': 4,
                       })
          end
          items << h(:text, { attrs: { y: y, fill: 'white', 'font-size': 30 } }, name)
          items << h(:text, { attrs: { y: y + 37, fill: '#ffe1c1', 'font-size': 28 } }, revenue)
          items
        end
      end
    end
  end
end
