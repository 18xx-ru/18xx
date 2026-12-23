# frozen_string_literal: true

module Engine
  module Game
    module EdgeConnections
      attr_reader :edge_stops

      def connect_hexes
        super
        @edge_stops = {}
        self.class::EDGE_CONNECTIONS.each do |id, connection|
          edges = connection.fetch(:edges)
          town = connection[:town]
          name = town ? town.fetch(:name, id) : id
          raise GameError, "Duplicate hex #{id}" if hex_by_id(id)
          raise GameError, "Duplicate edge stop #{name}" if @edge_stops.key?(name)

          valid = edges.size == 2 && edges.all? { |hex, edge| hex_by_id(hex) && Tile::ALL_EDGES.include?(edge) }
          raise GameError, "Expected two valid hex edges for #{id}" unless valid

          a, b = edges.values.map { |edge| Hex.invert(edge) }
          code = if town
                   "town=revenue:#{town.fetch(:revenue, 0)};path=a:#{a},b:_0;path=a:#{b},b:_0"
                 else
                   "path=a:#{a},b:#{b}"
                 end
          tile = Tile.from_code(name, :gray, code, preprinted: true)
          link = Hex.new(id, layout: layout, axes: axes, tile: tile, location_name: name)
          link.ignore_for_axes = true
          edges.each { |hex, edge| hex_by_id(hex).connect_edge(edge, link) }
          @hexes << link
          @edge_stops[name] = tile.towns.first if town
        end
        update_cache(:hexes)
      end
    end
  end
end
