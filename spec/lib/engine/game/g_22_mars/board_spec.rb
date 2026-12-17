# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G22Mars::Game do
  let(:game) { described_class.new(%w[A B C D], seed: 1, optional_rules: [:fixed_map]) }

  it 'rotates and shuffles seeded regions with reservations, mines and frame exits intact' do
    first = described_class.new(%w[A B C D], seed: 2)
    same = described_class.new(%w[A B C D], seed: 2)
    other = described_class.new(%w[A B C D], seed: 3)

    expect(first.board_coordinates).to eq(same.board_coordinates)
    expect(first.board_coordinates).not_to eq(other.board_coordinates)
    expect(first.board_coordinates).not_to eq(game.board_coordinates)
    expect(first.board_coordinates.values).to match_array(game.board_coordinates.values)
    first.corporations.each do |corp|
      expect(first.hex_by_id(corp.coordinates).tile.cities[corp.city || 0]).to be_reserved_by(corp)
    end
    first.mining_areas.each_value { |id| expect(first.hex_by_id(id).location_name).to start_with('Mining Area') }
    expect(first.edge_stops.transform_values(&:signature)).to eq(game.edge_stops.transform_values(&:signature))
  end
end
