# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../lib/engine/game/edge_connections'

describe Engine::Game::EdgeConnections do
  let(:connection) { { edges: { 'D3' => 2, 'J3' => 4 } } }
  let(:game) do
    links = { 'Z1' => connection }
    Class.new(Engine.game_by_title('1889')) do
      include Engine::Game::EdgeConnections

      const_set(:EDGE_CONNECTIONS, links)
    end.new(%w[A B C])
  end

  def run(distance)
    cities = connection[:edges].map do |id, edge|
      tile = Engine::Tile.from_code(id, :yellow, "city=revenue:20;path=a:#{edge},b:_0")
      game.hex_by_id(id).lay(tile)
      tile.cities.first
    end
    train = game.trains.find { |t| t.distance == distance }
    train.owner = game.corporations.first
    cities.first.place_token(train.owner, train.owner.tokens.first, free: true, check_tokenable: false)
    route = Engine::Route.new(game, game.phase, train)
    [cities.first, *game.edge_stops.values, cities.last].each { |node| route.touch_node(node) }
    route
  end

  it 'joins the edges without a stop when the town is omitted' do
    route = run(2)
    expect(game.edge_stops).to be_empty
    expect(route.visited_stops.size).to eq(2)
    expect(route.paths.map(&:hex)).to include(game.hex_by_id('Z1'))
    expect(route.revenue).to eq(40)
  end

  it 'counts a zero-revenue town as a stop' do
    connection[:town] = { revenue: 0 }
    expect { run(2).revenue }.to raise_error(Engine::RouteTooLong)
  end

  it 'allows a train with enough stops to visit a free town' do
    connection[:town] = { revenue: 0 }
    route = run(3)
    expect(route.visited_stops[1]).to eq(game.edge_stops.fetch('Z1'))
    expect(route.revenue).to eq(40)
  end

  it 'uses the configured name and pays the town once' do
    connection[:town] = { name: 'Pass', revenue: 30 }
    route = run(3)
    expect(route.visited_stops[1]).to eq(game.edge_stops.fetch('Pass'))
    expect(route.revenue).to eq(70)
  end

  it 'rejects invalid endpoints during setup' do
    connection[:edges]['D3'] = 6
    expect { game }.to raise_error(Engine::GameError, /two valid hex edges/)
  end
end
