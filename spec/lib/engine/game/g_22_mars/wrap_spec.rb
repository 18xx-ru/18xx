# frozen_string_literal: true

require_relative '../../../../../lib/engine'

describe Engine::Game::G22Mars::Game do
  let(:game) { described_class.new(%w[A B C], seed: 1) }
  let(:corporation) { game.corporations.first }

  def station(id, edge)
    cities = ['city=revenue:20,slots:3'] * [game.hex_by_id(id).tile.cities.size, 1].max
    tile = Engine::Tile.from_code('station', :yellow, (cities + ["path=a:#{edge},b:_0"]).join(';'))
    game.hex_by_id(id).lay(tile)
    tile.cities.first
  end

  def run(nodes, distance)
    train = game.trains.find { |t| t.distance == distance }
    train.owner = corporation
    route = Engine::Route.new(game, game.phase, train)
    route.routes = [route]
    nodes.each { |node| route.touch_node(node) }
    route
  end

  described_class::WRAP_EXITS.each do |id, exits|
    exits.each_with_index do |(label, a, ea, b, eb), index|
      it "connects both ends of #{label} through its own stop" do
        towns = game.hex_by_id(id).tile.towns
        town = towns.fetch(index)
        left = station(a, ea)
        right = station(b, eb)
        left.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
        [[left, town, right], [right, town, left]].each do |nodes|
          route = run(nodes, 3)
          expect(route.visited_stops).to contain_exactly(*nodes)
          expect(route.revenue).to eq(50)
          expect(route.get_node_chains(left, right)).to be_empty
          (towns - [town]).each { |other| expect(route.get_node_chains(left, other)).to be_empty }
        end
        expect { run([left, town, right], 2).revenue }.to raise_error(Engine::RouteTooLong)
      end
    end
  end

  it 'keeps the short frame connections as ordinary track' do
    frame = game.hexes.find do |hex|
      hex.tile.color == :gray && hex.tile.paths.any? do |path|
        path.exits.size == 2 && path.exits.all? { |edge| hex.neighbors[edge]&.tile&.color == :white }
      end
    end
    path = frame.tile.paths.find do |p|
      p.exits.size == 2 && p.exits.all? { |edge| frame.neighbors[edge]&.tile&.color == :white }
    end
    nodes = path.exits.map { |edge| station(frame.neighbors.fetch(edge).id, frame.invert(edge)) }
    nodes.first.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    route = run(nodes, 2)
    expect(route.paths).to include(path)
    expect(route.revenue).to eq(40)
  end

  it 'runs a two-stop route on ordinary track' do
    left = station('C6', 0)
    right = station('C8', 3)
    left.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    expect(run([left, right], 2).revenue).to eq(40)
  end
end
