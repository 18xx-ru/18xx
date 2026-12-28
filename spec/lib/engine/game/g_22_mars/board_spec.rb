# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G22Mars::Game do
  let(:game) { described_class.new(%w[A B C D], seed: 105_100) }
  let(:step) { Engine::Game::G22Mars::Step }
  let(:corporation) { game.corporation_by_id('TRE') }

  def start(corp)
    game.par_corporation(corp, game.stock_market.par_prices.first)
    game.share_pool.buy_shares(game.players.first, corp.presidents_share)
    game.place_home_token(corp)
  end

  def operate(*steps, entity: nil)
    round = Engine::Round::Operating.new(game, steps)
    round.entities = [entity] if entity
    game.instance_variable_set(:@round, round)
    game.graph.clear_graph_for_all
    round.setup
    round
  end

  def lay(entity, hex, name)
    track = game.round.step_for(entity, 'lay_tile')
    tile = track.upgradeable_tiles(entity, hex).find { |option| option.name == name }
    expect(tile).not_to be_nil
    game.round.process_action(Engine::Action::LayTile.new(entity, tile: tile, hex: hex, rotation: tile.rotation))
    tile
  end

  def place(city, corp, type)
    corp.find_token_by_type(type).tap { |token| city.place_token(corp, token, free: true, check_tokenable: false) }
  end

  def add_track(hex, exits)
    tile = Engine::Tile.from_code('station', :yellow, "city=revenue:10;#{exits.map { |e| "path=a:#{e},b:_0" }.join(';')}")
    hex.lay(tile)
    tile.cities.first
  end

  def route_through(*stops)
    train = game.trains.find { |t| t.name == '3' }
    train.owner = corporation
    route = Engine::Route.new(game, game.phase, train)
    route.routes = [route]
    stops.each { |stop| route.touch_node(stop) }
    route
  end

  def revolt
    game.instance_variable_set(:@revolt_happened, true)
    game.revolt_colonies!
  end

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

  %w[CC6 CC9].product(%w[CC14 CC15]).each do |green, brown|
    it "keeps both clusters connected through #{green}, #{brown} and CC17" do
      company = game.corporation_by_id('SRC')
      start(company)
      hex = game.hex_by_id(company.coordinates)
      hex.lay(game.tiles.find { |tile| tile.name == green })
      4.times { game.phase.next! }

      [brown, 'CC17'].each do |name|
        exits = company.tokens.first.city.exits
        operate(step::Track)
        tile = lay(company, hex, name)

        expect(company.tokens.first.city.exits).to include(*exits)
        expect(tile.paths.all?(&:city)).to be(true)
        expect(tile.cities.map { |city| city.exits.size }.sort).to eq([2, name == brown ? 3 : 4])
      end
    end
  end

  it 'requires laying on an unbuilt home and lets the first C-C builder move both home markers' do
    company = game.corporation_by_id('SRC')
    reservation = game.corporation_by_id('REX')
    start(company)
    hex = game.hex_by_id(company.coordinates)
    round = operate(step::ColonySlots, step::Track)

    expect(round.active_step.available_hex(company, game.hex_by_id('H5'))).to be_nil
    lay(company, hex, 'CC1')
    expect(round.active_step.choices).to include('01', '10')
    expect { round.process_action(Engine::Action::Choose.new(company, choice: '00')) }.to raise_error(Engine::GameError)
    round.process_action(Engine::Action::Choose.new(company, choice: '10'))
    original_exits = company.placed_tokens.first.city.exits
    expect(hex.tile.cities.first).to be_reserved_by(reservation)
    expect(hex.tile.cities.last).to be_tokened_by(company)

    game.phase.next!
    operate(step::ColonySlots, step::Track)
    green_tile = game.round.active_step.upgradeable_tiles(company, hex).find { |tile| tile.color == :green }
    lay(company, hex, green_tile.name)
    expect(company.placed_tokens.first.city.exits).to include(*original_exits)
    start(reservation)
    expect(reservation.placed_tokens.first.city).not_to eq(company.placed_tokens.first.city)
  end

  it 'allows a first yellow lay under a revolt token but prevents a later upgrade' do
    start(corporation)
    home = game.hex_by_id(corporation.coordinates)
    home.lay(game.tiles.find { |tile| tile.name == 'M3' })
    hex = game.hex_by_id('E6')
    token = place(hex.tile.cities.first, corporation, :convict)
    revolt
    game.phase.next!
    round = operate(step::ColonySlots, step::Track)

    expect(round.active_step.available_hex(corporation, home)).to be_nil
    lay(corporation, hex, 'CC1')
    round.process_action(Engine::Action::Choose.new(corporation, choice: '10'))
    expect(token.hex).to eq(hex)
    expect(game.revolting?(token.city)).to be(true)
    expect(token.city.blocks?(corporation)).to be(true)
    expect((hex.tile.cities - [token.city]).first.blocks?(corporation)).to be(false)

    track = operate(step::ColonySlots, step::Track).active_step
    expect(track.upgradeable_tiles(corporation, hex)).to be_empty
    expect(track.upgradeable_tiles(corporation, home)).not_to be_empty
  end

  it 'blocks through routes even when the first track is laid after the revolt' do
    start(corporation)
    hex = game.hex_by_id('C8')
    token = place(hex.tile.cities.first, corporation, :convict)
    revolt
    round = operate(step::ColonySlots, step::Track)
    tile = game.tiles.find { |t| t.name == 'M1' }
    round.process_action(Engine::Action::LayTile.new(corporation, tile: tile, hex: hex, rotation: 1))

    left, right = game.edge_stops.values_at('outpost-3', 'outpost-4')
    expect(route_through(left, token.city).revenue).to eq(10)
    expect { route_through(left, token.city, right).revenue }.to raise_error(Engine::GameError, /Route is not connected/)
  end

  it 'offers Infrastructure Push one color early and spends the permit as the normal track action' do
    start(corporation)
    hex = game.hex_by_id(corporation.coordinates)
    operate(step::ColonySlots, step::Track)
    yellow = lay(corporation, hex, 'M3')
    round = operate(step::ColonySlots, step::Track)
    expect(round.active_step.upgradeable_tiles(corporation, hex)).to be_empty

    permit = game.company_by_id('IP')
    game.assign_card!(permit, corporation)
    lay(corporation, hex, 'M6')
    expect(permit).to be_closed
    expect(round.num_laid_track).to eq(1)
    expect(game.tiles).to include(yellow)
    expect(hex.tile.cities.first).to be_tokened_by(corporation)
  end

  it 'keeps the amusement park out of normal upgrades even when green tiles are available' do
    start(corporation)
    game.phase.next! until game.phase.tiles.include?(:green)
    track = operate(step::Track).active_step
    town = game.hex_by_id('D7')
    expect(track.potential_tiles(corporation, town).map(&:name)).not_to include('AAP')
  end

  it 'uses the amusement park as a free extra lay in the yellow phase' do
    start(corporation)
    park = game.company_by_id('AAP')
    game.assign_card!(park, corporation)
    round = operate(step::AmusementPark, step::ColonySlots, step::Track)
    home = game.hex_by_id(corporation.coordinates)
    expect(round.step_for(park, 'lay_tile').available_hex(park, home)).to be_nil
    town = game.hex_by_id('D7')
    park_step = round.step_for(park, 'lay_tile')
    expect(park_step.available_hex(park, town)).to be_nil
    tile = game.tile_by_id('AAP-0')
    action = Engine::Action::LayTile.new(park, tile: tile, hex: town, rotation: 0)
    expect { round.process_action(action) }.to raise_error(Engine::GameError, /legally rotated/)

    round.process_action(Engine::Action::LayTile.new(corporation, hex: home, tile: game.tile_by_id('M3-0'), rotation: 0))
    expect(park_step.legal_tile_rotations(park, town, tile)).to contain_exactly(0, 2, 3, 4)
    lay(park, town, 'AAP')
    expect(park).to be_closed
    expect(round.num_laid_track).to eq(1)
  end

  it 'requires a connection to the existing track before the park can replace a yellow outpost' do
    start(corporation)
    park = game.company_by_id('AAP')
    game.assign_card!(park, corporation)
    game.hex_by_id(corporation.coordinates).lay(game.tile_by_id('M3-0'))
    town = game.hex_by_id('D7')
    yellow = game.tile_by_id('3-0')
    yellow.rotate!(2)
    town.lay(yellow)
    round = operate(step::AmusementPark, step::Track)

    expect(game.graph.connected_hexes(corporation)[town]).to eq([0])
    expect(round.step_for(park, 'lay_tile').available_hex(park, town)).to be_nil
    action = Engine::Action::LayTile.new(park, tile: game.tile_by_id('AAP-0'), hex: town, rotation: 0)
    expect { round.process_action(action) }.to raise_error(Engine::GameError, /legally rotated/)
    expect(town.tile).to be(yellow)
    expect(park).not_to be_closed
  end

  it 'keeps mines unavailable without the permit and stops the permit income when a mine is first built' do
    miner = game.corporation_by_id('SMC')
    start(miner)
    home = game.hex_by_id(miner.coordinates)
    mine = game.hex_by_id(game.mining_areas.fetch('MAG'))
    add_track(home, [home.neighbor_direction(mine)])
    round = operate(step::Track)

    expect(round.active_step.available_hex(miner, mine)).to be_nil
    permit = game.company_by_id('MAG')
    game.assign_card!(permit, miner)
    expect(round.active_step.available_hex(miner, mine)).not_to be_nil
    lay(miner, mine, '7')
    expect(permit.revenue).to eq(0)
  end

  it 'allows only matching, connected colonies and handles revolt per C-C cluster' do
    before_hex = game.hex_by_id('D5')
    middle_hex = game.hex_by_id('D7')
    home_hex = game.hex_by_id(corporation.coordinates)
    start(corporation)
    stop = add_track(before_hex, [before_hex.neighbor_direction(middle_hex)])
    home = add_track(home_hex, [home_hex.neighbor_direction(middle_hex)])
    middle_hex.lay(Engine::Tile.from_code('clusters', :green,
                                          'label=CC;city=revenue:30,slots:2;city=revenue:30,slots:2;' \
                                          'path=a:0,b:_0;path=a:3,b:_0;path=a:2,b:_1;path=a:5,b:_1'))
    city, other = middle_hex.tile.cities
    outsider = game.corporation_by_id('NWC')
    place(city, corporation, :convict)

    expect(game.colony_allowed?(outsider.find_token_by_type(:convict), city)).to be(true)
    expect(game.colony_allowed?(outsider.find_token_by_type(:tourist), city)).to be(false)
    expect(game.colony_allowed?(corporation.find_token_by_type(:miner), other)).to be(false)
    revolt
    expect(game.colony_allowed?(outsider.find_token_by_type(:miner), city)).to be(false)
    expect(game.colony_allowed?(outsider.find_token_by_type(:miner), other)).to be(true)
    expect(route_through(home, city, stop).revenue).to eq(30)

    place(city, game.corporation_by_id('IG'), :normal)
    expect(city.blocks?(corporation)).to be(true)
    expect { route_through(home, city, stop).revenue }.to raise_error(Engine::GameError, /Route is not connected/)
    expect(route_through(home, city).revenue).to eq(20)
  end

  it 'distinguishes colony types with icons or letters and adds the owner on the map' do
    start(corporation)
    home = game.hex_by_id(corporation.coordinates)
    destination = game.hex_by_id('D7')
    add_track(home, [home.neighbor_direction(destination)])
    city = add_track(destination, [destination.neighbor_direction(home)])
    round = operate(step::Token)
    tokens = corporation.tokens

    expect(tokens.first.logo).to eq(corporation.logo)
    prefix = '/logos/22Mars/colonies.svg#TRE-'
    expect(tokens.drop(1).map(&:logo)).to eq(%w[miner tourist convict].map { |type| prefix + type })
    expect(tokens.drop(1).map(&:simple_logo)).to eq(%w[M T C].map { |letter| prefix + letter })

    round.process_action(Engine::Action::PlaceToken.new(corporation, city: city, slot: 0, token_type: :convict))
    convict = city.tokens.first
    expect(convict.logo).to end_with('#TRE-convict-map')
    expect(convict.simple_logo).to end_with('#TRE-C-map')
    revolt
    expect(convict).to have_attributes(status: :flipped, logo: prefix + 'convict-map', simple_logo: prefix + 'C-map')
  end

  it 'offers token placement only on the reachable cluster of a C-C hex' do
    company = game.corporation_by_id('SRC')
    home = game.hex_by_id(corporation.coordinates)
    destination = game.hex_by_id('E8')
    edge = destination.neighbor_direction(home)
    start(corporation)
    add_track(home, [home.neighbor_direction(destination)])
    destination.lay(Engine::Tile.from_code('clusters', :green,
                                           "label=CC;city=revenue:30;city=revenue:30;path=a:#{edge},b:_0;" \
                                           "path=a:#{(edge + 1) % 6},b:_1"))
    city, other = destination.tile.cities
    round = operate(step::Token)
    tokener = round.active_step

    expect(tokener.available_hex(corporation, destination)).to be(true)
    expect(tokener.available_token_slot?(corporation, city, 0)).to be(true)
    expect(tokener.selectable_token_choices(corporation, other)).to be_empty
    wrong_city = Engine::Action::PlaceToken.new(corporation, city: other, slot: 0, token_type: :miner)
    expect { round.process_action(wrong_city) }.to raise_error(Engine::GameError, /not connected/)
    city.add_reservation!(company, 0)
    expect(tokener.available_token_slot?(corporation, city, 0)).to be(false)
  end

  it 'gates the military base on both revolt and phase, permits a first lay, and preserves a home reservation' do
    hex = game.hex_by_id(corporation.coordinates)
    black = game.tiles.find { |tile| tile.name == 'MB' }
    other = game.corporation_by_id('SRC')

    expect(game.upgrades_to?(hex.tile, black)).to be_falsey
    game.phase.next! until game.phase.tiles.include?(:black)
    expect(game.upgrades_to?(hex.tile, black)).to be_falsey
    revolt
    expect(game.upgrades_to?(hex.tile, black)).to be(true)
    expect(game.upgrades_to?(game.hex_by_id(other.coordinates).tile, black)).to be(false)

    city = hex.tile.cities.first
    expect(city).to be_reserved_by(corporation)
    hex.lay(black)
    game.build_military_base!(black.cities.first)
    game.arrange_colonies!(black, '120')
    start(corporation)
    expect(black.cities.first.tokens[2]).to eq(corporation.placed_tokens.first)
    expect(game.black_revenue(corporation, black.cities.first)).to eq(50)
  end

  it 'clears revolt markers, lets the builder assign occupied military slots, and honors a later slot choice' do
    start(corporation)
    hex = game.hex_by_id(corporation.coordinates)
    old_tile = game.tiles.find { |tile| tile.name == 'M9' }
    hex.lay(old_tile)
    city = old_tile.cities.first
    convict = place(city, game.corporation_by_id('IG'), :convict)
    robot_card = game.company_by_id('RF')
    game.assign_card!(robot_card, corporation)
    game.place_factory!(robot_card, city, false)
    revolt
    expect(game.blocked_by_revolt?(corporation)).to be(true)
    game.phase.next! until game.phase.tiles.include?(:black)

    round = operate(step::ColonySlots, step::Track)
    black = lay(corporation, hex, 'MB')
    expect(round.active_step.choices.size).to eq(6)
    round.process_action(Engine::Action::Choose.new(corporation, choice: '021'))
    city = black.cities.first
    expect(city.tokens.map { |token| token&.type }).to eq([:normal, :robot, nil])
    expect(city.slot_icons.values.map(&:name)).to eq(%w[green red yellow])
    expect(convict.corporation.tokens).not_to include(convict)
    expect(game.blocked_by_revolt?(corporation)).to be(false)

    guest = game.corporation_by_id('NWC')
    start(guest)
    home = game.hex_by_id(guest.coordinates)
    add_track(home, [home.neighbor_direction(hex)])
    round = operate(step::Token, entity: guest)
    wrong_slot = Engine::Action::PlaceToken.new(guest, city: city, slot: 1, token_type: :miner)
    expect { round.process_action(wrong_slot) }.to raise_error(Engine::GameError, /open colony slot/)
    place_token = Engine::Action::PlaceToken.new(guest, city: city, slot: 2, token_index: 1).to_h
    round.process_action(Engine::Action::PlaceToken.from_h(place_token, game))

    expect(city.tokens[2]).to have_attributes(corporation: guest, type: :miner)
    expect([corporation, guest, game.corporation_by_id('MS')].map { |corp| game.black_revenue(corp, city) }).to eq([70, 50, 30])
  end

  context 'with three regions' do
    let(:extra_rule) { [] }
    let(:game) { described_class.new(%w[A B], seed: 5887, optional_rules: extra_rule) }
    let(:alt_hex) { game.hex_by_id('H13') }

    def try_crossing
      west = game.hex_by_id('G8')
      east = game.hex_by_id('I8')
      a = add_track(west, [0])
      b = add_track(east, [0])
      place(a, corporation, :normal)
      route_through(a, alt_hex.tile.nodes.first, b)
    end

    it 'replaces a region and its mine with a single outpost accessible from any edge' do
      expect(game.corporations.size).to eq(6)
      expect(game.mining_areas.keys).to eq(['MAG'])
      expect(alt_hex.location_name).to eq('Red Desert')
      expect(alt_hex.tile.towns.size).to eq(1)
      expect(alt_hex.tile.exits.sort).to eq((0..5).to_a)
      expect(game.upgrades_to?(alt_hex.tile, game.tiles.find { |tile| tile.name == 'AAP' })).to be(false)
      expect(try_crossing.revenue).to eq(40)
    end

    context 'with Olympus Mons' do
      let(:extra_rule) { [:olympus_mons] }

      it 'replaces the alternate outpost with an impassable zero-value stop' do
        expect(alt_hex.location_name).to eq('Olympus Mons')
        stop = alt_hex.tile.nodes.first
        expect(stop).to be_offboard
        expect(stop.blocks?(corporation)).to be(true)
        route = try_crossing
        expect(stop.route_revenue(game.phase, route.train)).to eq(0)
        expect { route.revenue }.to raise_error(Engine::GameError, /Route is not connected/)
      end
    end
  end
end
