# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G22Mars::Game do
  let(:game) { described_class.new(%w[A B C], seed: 105_100) }
  let(:corporation) { game.corporation_by_id('SMC') }
  let(:other) { game.corporation_by_id('TRE') }

  def station(id, edges, value)
    paths = edges.map { |edge| "path=a:#{edge},b:_0" }
    tile = Engine::Tile.from_code(id, :green, "city=revenue:#{value},slots:2;#{paths.join(';')}")
    game.hex_by_id(id).lay(tile)
    tile.cities.first
  end

  def route_for(name, stops)
    train = game.trains.find { |t| t.name == name }
    game.buy_train(corporation, train, :free)
    route = Engine::Route.new(game, game.phase, train)
    route.routes = [route]
    stops.each { |stop| route.touch_node(stop) }
    route
  end

  it 'doubles the better endpoint for a 7 and both endpoints for an 8, including tokens' do
    left = station('D5', [3], 20)
    right = station('D15', [0], 30)
    left.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    right.place_token(other, other.find_token_by_type(:convict), free: true, check_tokenable: false)
    nodes = [left, game.edge_stops.fetch('outpost-C'), right]
    expect(route_for('7', nodes).revenue).to eq(140)
    expect(route_for('8', nodes.reverse).revenue).to eq(170)
  end

  it 'only extends the hyperdrive train when its route includes an outpost' do
    left = station('D5', [3], 20)
    right = station('D15', [0], 30)
    left.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    route = route_for('2', [left, game.edge_stops.fetch('outpost-C'), right])
    expect { route.revenue }.to raise_error(Engine::RouteTooLong)
    game.attach_hyperdrive!(game.company_by_id('PH'), route.train)
    expect(route.revenue).to eq(70)
    expect(game.route_train_distance(route, game.train_by_id('2-1'))).to eq(2)
    expect(game.route_train_distance(Engine::Route.new(game, game.phase, route.train), route.train)).to eq(2)
  end
end
