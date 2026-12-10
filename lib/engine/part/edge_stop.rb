# frozen_string_literal: true

require_relative 'town'

module Engine
  module Part
    # A stop between two board edges. Its identity survives tile upgrades on either side.
    class EdgeStop < Town
      attr_reader :signature, :ends

      def initialize(signature, ends, revenue)
        super(revenue)
        @signature = signature
        valid = ends.size == 2 && ends.uniq.size == 2 && ends.all? { |hex, edge| (0..5).cover?(edge) && !hex.all_neighbors[edge] }
        raise GameError, 'An edge stop needs two distinct, unoccupied board edges' unless valid

        @ends = ends
        (first, exit_edge), (second, entry_edge) = ends
        first.connect_edge(exit_edge, second, entry_edge, self)
        second.connect_edge(entry_edge, first, exit_edge, self)
      end

      def hex
        @ends.first.first
      end

      def each_route_start
        @ends.each { |hex, edge| hex.paths[edge].each { |path| yield path, edge } }
      end

      def route_end?(path, entry_stop)
        entry_stop != self && path.exits.any? { |edge| path.hex.edge_links&.[](edge) == self }
      end
    end
  end
end
