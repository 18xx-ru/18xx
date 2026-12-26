# frozen_string_literal: true

require 'lib/hex'
require 'lib/settings'
require 'view/game/part/location_name'
require 'view/game/part/single_revenue'
require 'view/game/part/track'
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
          shapes = []
          entries = []
          active = []
          outer.each do |hex|
            x, y = Hex.coordinates(hex, @start_pos)
            x -= cx
            y -= cy
            shapes << terrain(x, y)
            hex.tile.paths.each do |path|
              index = @routes.index { |route| route.paths.include?(path) }
              color = index && route_prop(index, :color)
              entry = if stop.offboard?
                        arrow(x, y, path, stop, color)
                      else
                        track(x, y, path.exits.first, color)
                      end
              (index ? active : entries) << entry
            end
          end
          shapes.concat(entries).concat(active)
          shapes << terrain(0, 0, border: !stop.offboard?)
          shapes << h(:g, { attrs: { transform: 'scale(1.5) translate(0 -14)' } }, [
            h(Part::LocationName, tile: center.tile, region_use: Hash.new(0)),
            h(Part::SingleRevenue, revenue: stop.max_revenue, force: true, transform: 'translate(0 32)'),
          ])
          attrs = {
            id: 'alternative-region',
            transform: "translate(#{cx} #{cy})",
            cursor: @selected_route ? 'pointer' : 'default',
            'text-anchor': 'middle',
          }
          h(:g, { attrs: attrs, on: { click: -> { touch_node(stop) } } }, shapes)
        end

        private

        def terrain(x, y, border: false)
          h(:polygon, attrs: {
              points: Lib::Hex::POINTS,
              transform: "translate(#{x} #{y})",
              fill: '#9a492b',
              stroke: border ? '#ffe1c1' : '#9a492b',
              'stroke-width': border ? 3 : 1,
            })
        end

        def arrow(x, y, path, stop, color)
          arrow = h(Part::TrackOffboard, path: path, offboard: stop, region_use: Hash.new(0),
                                         border_props: Part::Track::BORDER_PROPS[path.track],
                                         color: color || 'black', width: color ? 16 : Part::Track::TRACK[path.track][:width])
          h(:g, { attrs: { transform: "translate(#{x} #{y})" } }, arrow)
        end

        def track(x, y, edge, color)
          angle = edge * Math::PI / 3
          dx = -Math.sin(angle)
          dy = Math.cos(angle)
          d = "M #{x + (dx * 87)} #{y + (dy * 87)} Q #{x} #{y} 0 0"
          h(:path, attrs: { d: d, fill: 'none', stroke: color || '#ffe1c1', 'stroke-width': color ? 11 : 5 })
        end
      end
    end
  end
end
