# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G22Mars::Game do
  let(:game) { described_class.new(%w[A B C D], seed: 1, optional_rules: [:fixed_map]) }

  it 'provides the printed tile supply, including the park and military base' do
    expect(game.tiles.map(&:color).tally).to eq(yellow: 25, green: 28, brown: 18, gray: 7, black: 1)
  end

  it 'preserves the printed order around the outpost in the TRE region under rotation' do
    rotated = described_class.new(%w[A B C D], seed: 31)
    ring = %w[D9 C8 C6 D5 E6 E8].map { |id| rotated.hex_by_id(rotated.board_coordinates.fetch(id)) }
    expect(ring.map { |hex| hex.tile.cities.size }).to eq([1, 1, 2, 0, 2, 0])
  end

  it 'reproduces a hotseat map from the entered seed independently of the game ID' do
    players = %w[A B C D]
    saved = {
      'id' => 'hs_map_101',
      'title' => '22Mars',
      'players' => players.map { |name| { 'name' => name } },
      'settings' => { 'seed' => '2233' },
    }
    loaded = Engine::Game.load(saved)
    same = described_class.new(players, id: 202, seed: 2233)
    expect(loaded.seed).to eq(2233)
    expect(loaded.board_coordinates).to eq(same.board_coordinates)
    expect(loaded.clone([]).board_coordinates).to eq(same.board_coordinates)
    expect(loaded.corporations.map(&:coordinates)).to eq(same.corporations.map(&:coordinates))
    expect(loaded.mining_areas).to eq(same.mining_areas)
  end

  it 'uses the game ID only when the seed is blank' do
    players = %w[A B]
    blank = described_class.new(players, id: 'hs_map_123', seed: '')
    zero = described_class.new(players, id: 'hs_map_123', seed: '0')
    expect(blank.board_coordinates).to eq(described_class.new(players, seed: 123).board_coordinates)
    expect(zero.board_coordinates).to eq(described_class.new(players, seed: 0).board_coordinates)
  end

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

  it 'does not reveal the parity of the revolt round through region rotations' do
    regions = described_class::REGIONS
    draws = Hash.new { |hash, parity| hash[parity] = [] }
    32.times do |seed|
      seeded = described_class.new(%w[A B C D], seed: seed)
      positions = seeded.board_coordinates
      first = regions.find { |region| positions[region.first] == regions.first.first }
      rotation = regions.first.drop(1).index(positions[first[1]])
      draws[rotation.even?] << seeded.instance_variable_get(:@revolt_round)
    end
    [true, false].each { |parity| expect(draws[parity].uniq.sort).to eq([5, 6, 7, 8]) }
  end
end
