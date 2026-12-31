# frozen_string_literal: true

require_relative '../../../../../lib/engine'
require_relative '../../../../../lib/engine/auto_router'

describe Engine::Game::G22Mars::Game do
  let(:game) { described_class.new(%w[A B C], seed: 105_100) }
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

  def submit(saved)
    action = Engine::Action::RunRoutes.from_h(JSON.parse(JSON.generate(saved)), game)
    game.preprocess_action(action)
    action.routes.first
  end

  # Printed board edges from the setup diagram, in saved game ID order (Z1–Z18).
  [
    %w[A C6:3 C14:0], %w[B D5:2 D15:1], %w[C D5:3 D15:0], %w[D D5:4 D15:5], %w[E E6:3 E14:0],
    %w[F G6:3 G14:0], %w[G H5:2 H15:1], %w[H H5:3 H15:0], %w[I H5:4 H15:5], %w[J I6:3 I14:0],
    %w[4 C8:1 I8:5], %w[3 C8:2 I8:4], %w[2 C6:1 I6:5], %w[1 C6:2 I6:4],
    %w[8 C14:1 I14:5], %w[7 C14:2 I14:4], %w[6 C12:1 I12:5], %w[5 C12:2 I12:4]
  ].each_with_index do |(label, first, last), index|
    it "connects #{first} and #{last} through outpost #{label}" do
      town = game.edge_stops.fetch("outpost-#{label}")
      expect(town.hex.id).to eq("Z#{index + 1}")
      left, right = [first, last].map do |point|
        hex, edge = point.split(':')
        station(hex, edge.to_i)
      end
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
        loaded = submit(saved)
        expect(loaded.visited_stops).to contain_exactly(*nodes)
        expect(loaded.paths).to eq(original.paths)
        expect(loaded.revenue).to eq(60)
        payload = JSON.parse(JSON.generate(saved))
        payload['routes'].first['connections'].first['to'] = 'outpost-unknown'
        expect { submit(payload) }.to raise_error(Engine::GameError)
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

    corporation.operating_history[[1, 1]] = Engine::OperatingInfo.new([original], nil, original.revenue, [])
    hex.lay(game.tiles.find { |tile| tile.name == 'CC6' })
    previous = Engine::Route.new(
      game, game.phase, original.train, connection_hexes: original.connection_hexes, nodes: original.node_signatures
    )
    expect(previous.visited_stops).to contain_exactly(hex.tile.cities.last, right)
    updated = Engine::Action::RunRoutes.new(corporation, routes: [previous]).to_h
    expect(submit(updated).revenue).to eq(previous.revenue)
    expect { submit(saved) }.to raise_error(Engine::GameError, 'Unknown route connection')
  end

  it 'rejects disconnected segments even when each one is valid alone' do
    left = station('D5', [2, 3])
    right = station('D15', [1, 0])
    left.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    via_b = run([left, game.edge_stops.fetch('outpost-B'), right], 3)
    via_c = run([left, game.edge_stops.fetch('outpost-C'), right], 3)
    saved = Engine::Action::RunRoutes.new(corporation, routes: [via_b]).to_h
    saved['routes'].first['connections'][1] = via_c.connection_hexes.last
    expect { submit(saved) }.to raise_error(Engine::GameError, 'Disconnected route segments')
  end

  it 'reads a previous outpost signature and ignores cached revenue and hexes' do
    left = station('D5', 2)
    left.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    town = game.edge_stops.fetch('outpost-B')
    original = run([left, town], 2)
    saved = Engine::Action::RunRoutes.new(corporation, routes: [original]).to_h
    saved['routes'].first.merge!(
      'connections' => [{ 'from' => left.signature, 'hexes' => ['D5'], 'to' => 'outpost-B' }],
      'nodes' => [left.signature, 'outpost-B'], 'revenue' => 999, 'hexes' => ['D15']
    )
    loaded = submit(saved)
    expect(loaded.visited_stops).to contain_exactly(left, town)
    expect(loaded.hexes).to eq([left.hex, town.hex])
    expect(loaded.revenue).to eq(40)
  end

  it 'restores older outpost chains walked in the opposite direction to their endpoints' do
    city = station('D7', 3)
    city.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    game.hex_by_id('D5').lay(game.tiles.find { |tile| tile.name == '9' })
    town = game.edge_stops.fetch('outpost-C')
    saved = Engine::Action::RunRoutes.new(corporation, routes: [run([city, town], 2)]).to_h

    [[city.signature, %w[D5 D7], 'outpost-C'], ['outpost-C', %w[D7 D5], city.signature]].each do |from, hexes, to|
      saved['routes'].first['connections'] = [{ 'from' => from, 'hexes' => hexes, 'to' => to }]
      expect(submit(saved).revenue).to eq(40)
    end
  end

  it 'can run to an outpost when only one side has laid track' do
    left = station('D5', 2)
    left.place_token(corporation, corporation.tokens.first, free: true, check_tokenable: false)
    game.graph.clear
    expect(game.can_run_route?(corporation)).to be(true)
    expect(run([left, game.edge_stops.fetch('outpost-B')], 2).revenue).to eq(40)
  end

  it 'submits auto-routed runs starting at the second cluster of CC16' do
    rex = game.corporation_by_id('REX')
    hex = game.hex_by_id('H7')
    hex.lay(game.tile_by_id('CC16-0'))
    game.place_home_token(rex)
    token = corporation.find_token_by_type(:convict)
    hex.tile.cities.first.place_token(corporation, token, free: true, check_tokenable: false)
    game.hex_by_id('H9').lay(game.tile_by_id('4-0'))
    game.graph.clear

    { '7' => 200, '8' => 210 }.each do |name, revenue|
      train = game.trains.find { |t| t.name == name }
      train.owner = rex
      routes, = Engine::AutoRouter.new(game).path([train], rex)
      route = routes.fetch(train).find { |r| r.visited_stops.size == 3 }
      action = Engine::Action::RunRoutes.new(rex, routes: [route])
      expect(submit(action.to_h).revenue).to eq(revenue)
    end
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
