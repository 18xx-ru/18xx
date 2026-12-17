# frozen_string_literal: true

require_relative '../../../../../lib/engine'
require_relative '../../../../../lib/engine/auto_router'

describe Engine::Game::G22Mars::Game do
  let(:game) { described_class.new(%w[A B C], seed: 1, optional_rules: [:fixed_map]) }
  let(:corporation) { game.corporations.first }

  def station(id, edge)
    if (permit = game.mining_permit(game.hex_by_id(id)))
      game.assign_card!(game.company_by_id(permit), corporation)
    end
    cities = ['city=revenue:20,slots:3'] * [game.hex_by_id(id).tile.cities.size, 1].max
    tile = Engine::Tile.from_code('station', :yellow, (cities + Array(edge).map { |e| "path=a:#{e},b:_0" }).join(';'))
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

  described_class::WRAP_EXITS.each do |label, ((a, ea), (b, eb))|
    it "connects both ends of #{label} through its own stop" do
      town = game.edge_stops.fetch("outpost-#{label}")
      left = station(a, ea)
      right = station(b, eb)
      left.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
      [[left, town, right], [right, town, left]].each do |nodes|
        route = run(nodes, 3)
        expect(route.visited_stops).to contain_exactly(*nodes)
        expect(route.revenue).to eq(60)
        expect(route.get_node_chains(left, right)).to be_empty
        (game.edge_stops.values - [town]).each { |other| expect(route.get_node_chains(left, other)).to be_empty }
      end
      expect { run([left, town, right], 2).revenue }.to raise_error(Engine::RouteTooLong)
    end
  end

  it 'replays parallel B, C and D via the selected edges in either direction' do
    left = station('D5', [2, 3, 4])
    right = station('D15', [1, 0, 5])
    left.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    %w[B C D].each do |label|
      town = game.edge_stops.fetch("outpost-#{label}")
      [[left, town, right], [right, town, left]].each do |nodes|
        original = run(nodes, 3)
        saved = Engine::Action::RunRoutes.new(corporation, routes: [original]).to_h
        loaded = Engine::Action::RunRoutes.from_h(JSON.parse(JSON.generate(saved)), game).routes.first
        expect(loaded.visited_stops).to contain_exactly(*nodes)
        expect(loaded.paths).to eq(original.paths)
        expect(loaded.revenue).to eq(60)
        payload = JSON.parse(JSON.generate(saved).gsub(town.signature, 'outpost-unknown'))
        expect { Engine::Action::RunRoutes.from_h(payload, game).routes.first.visited_stops }.to raise_error(Engine::GameError)
      end
    end
  end

  it 'refills a previous route after a C-C upgrade swaps the city indices, but rejects stale submissions' do
    hex = game.hex_by_id('C6')
    hex.lay(game.tiles.find { |tile| tile.name == 'CC1' })
    left = hex.tile.cities.first
    right = station('C8', 3)
    right.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    original = run([left, right], 2)
    saved = Engine::Action::RunRoutes.new(corporation, routes: [original]).to_h

    hex.lay(game.tiles.find { |tile| tile.name == 'CC6' })
    previous = Engine::Route.new(
      game, game.phase, original.train, connection_hexes: original.connection_hexes, nodes: original.node_signatures
    )
    expect(previous.visited_stops).to contain_exactly(hex.tile.cities.last, right)
    updated = Engine::Action::RunRoutes.new(corporation, routes: [previous]).to_h
    expect(Engine::Action::RunRoutes.from_h(updated, game).routes.first.revenue).to eq(previous.revenue)
    expect { Engine::Action::RunRoutes.from_h(saved, game).routes.first.visited_stops }
      .to raise_error(Engine::GameError, 'Unknown route connection')
  end

  it 'can run to an outpost when only one side has laid track' do
    left = station('D5', 2)
    left.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    game.graph.clear
    expect(game.can_run_route?(corporation)).to be(true)
    expect(run([left, game.edge_stops.fetch('outpost-B')], 2).revenue).to eq(40)
  end

  it 'counts the outpost in auto-router candidates' do
    left = station('D5', 2)
    station('D15', 1)
    left.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    train = game.trains.find { |t| t.distance == 3 }
    train.owner = corporation
    game.graph.clear
    routes, = Engine::AutoRouter.new(game).path([train], corporation)
    expect(routes.fetch(train).map(&:revenue)).to include(40, 60)
    expect(routes.fetch(train).map(&:revenue)).not_to include(50)
  end

  it 'rejects two trains sharing the tracks to the same outpost' do
    left = station('D5', 2)
    right = station('D15', 1)
    left.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    town = game.edge_stops.fetch('outpost-B')
    routes = [run([left, town, right], 3), run([right, town, left], 4)]
    expect { game.check_overlap(routes) }.to raise_error(Engine::GameError, /reuse track/)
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
    expect(route.revenue).to eq(50)
  end

  it 'runs a two-stop route on ordinary track' do
    left = station('C6', 0)
    right = station('C8', 3)
    left.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    expect(run([left, right], 2).revenue).to eq(50)
  end
end
