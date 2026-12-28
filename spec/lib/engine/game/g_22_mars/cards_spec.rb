# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G22Mars::Game do
  let(:seed) { 105_100 }
  let(:players) { %w[A B C D] }
  let(:game) { described_class.new(players, seed: seed) }
  let(:player) { game.players.first }
  let(:corp) { game.corporations.first }
  let(:chooser) { game.round.steps.find { |step| step.is_a?(Engine::Game::G22Mars::Step::SpecialChoose) } }

  def start
    game.par_corporation(corp, game.stock_market.par_prices.first)
    game.share_pool.buy_shares(player, corp.presidents_share)
    game.take_charter_card!(corp)
  end

  def operate(*steps)
    round = Engine::Round::Operating.new(game, [
      Engine::Game::G22Mars::Step::SpecialChoose,
      Engine::Game::G22Mars::Step::TradeShares,
      *steps,
      Engine::Game::G22Mars::Step::UseCards,
    ])
    game.instance_variable_set(:@round, round)
    round.setup
  end

  def use(card, choice)
    game.round.process_action(Engine::Action::ChooseAbility.new(card, choice: choice))
  end

  def give(id, owner = player)
    card = game.company_by_id(id)
    game.assign_card!(card, owner)
    card
  end

  def station(id)
    tile = game.tiles.find { |t| t.name == 'M9' && !t.hex }
    game.hex_by_id(id).lay(tile)
    tile.cities.first
  end

  def place(city, type, corporation = corp)
    token = corporation.find_token_by_type(type)
    city.place_token(corporation, token, free: true, check_tokenable: false)
    token
  end

  def revolt
    game.instance_variable_set(:@revolt_happened, true)
    game.revolt_colonies!
    game.revolt_cards!
  end

  def route_for(train, *stops)
    route = Engine::Route.new(game, game.phase, train)
    route.routes = [route]
    stops.each { |stop| route.touch_node(stop) }
    route
  end

  it 'keeps four charter permits and all eligible mines on both board sizes' do
    [[2, []], [2, [:olympus_mons]], [3, [:three_regions]], [3, []], [4, []]].each do |count, options|
      names = %w[A B C D].take(count)
      g = described_class.new(names, seed: 7, optional_rules: options)
      expect(g.opening_permits.size).to eq(names.size)
      expect(g.opening_permits.none?(&:revolt?)).to be(true)
      expect(g.corporations.map { |c| c.companies.size }.uniq).to eq([1])
      expect(g.corporations.flat_map(&:companies).count { |card| !card.revolt? }).to eq(4)
      expect(g.companies.select(&:mining?).map(&:id)).to match_array(g.mining_areas.keys)
      expect(g.companies_to_payout).to be_empty
    end
  end

  it 'retains a purchased permit for income, discards a declined permit and replays the deal' do
    bought, declined = game.opening_permits
    cash = player.cash
    game.process_action(Engine::Action::Bid.new(player, company: bought, price: bought.value)).maybe_raise!
    3.times { game.process_action(Engine::Action::Pass.new(game.current_entity)).maybe_raise! }
    expect(player.cash).to eq(cash - bought.value)
    expect(player.companies).to eq([bought])
    expect(game.player_value(player)).to eq(player.cash)
    expect(declined).to be_closed
    expect(game.companies_to_payout).to eq([bought])
    replay = game.clone(game.raw_actions)
    expect(replay.company_by_id(bought.id).owner).to be(replay.players.first)
    expect(replay.company_by_id(declined.id)).to be_closed
  end

  it 'rejects a substitute permit or a discounted opening purchase' do
    first, other = game.opening_permits
    [Engine::Action::Bid.new(player, company: other, price: other.value),
     Engine::Action::Bid.new(player, company: first, price: 1)].each do |action|
      expect { game.round.process_action(action) }.to raise_error(Engine::GameError, /dealt permit/)
    end
  end

  it 'transfers income to the corporation on assignment and prevents using another player’s permit' do
    start
    mine = give('MAA')
    other = give('RF', game.players.last)
    operate
    expect(game.round.actions_for(other)).to be_empty
    expect { use(other, "assign #{corp.id}") }.to raise_error(Engine::GameError)
    use(mine, "assign #{corp.id}")
    expect(player.companies).not_to include(mine)
    expect(mine.owner).to be(corp)
    expect { game.payout_companies }.to change(corp, :cash).by(5)
    revolt
    expect(mine).not_to be_closed
    expect(other).to be_closed
  end

  it 'allows the park as the last action even when the corporation has no other card choices' do
    start
    (corp.companies + player.companies).each(&:close!)
    park = give('AAP', corp)
    game.place_home_token(corp)
    game.hex_by_id(corp.coordinates).lay(game.tile_by_id('M3-0'))
    steps = Engine::Game::G22Mars::Step
    operate(steps::AmusementPark)
    game.round.process_action(Engine::Action::Pass.new(corp))

    expect(game.round.active_step).to be_a(steps::UseCards)
    hex = game.hex_by_id('D7')
    tile = game.tiles.find { |t| t.name == 'AAP' }
    game.round.process_action(Engine::Action::LayTile.new(park, tile: tile, hex: hex, rotation: 0))
    expect(park).to be_closed
    expect(game.round).to be_finished
  end

  it 'allows an assigned Android Amusement Park to replace a yellow outpost tile' do
    start
    park = give('AAP', corp)
    game.place_home_token(corp)
    game.hex_by_id(corp.coordinates).lay(game.tile_by_id('M3-0'))
    game.instance_variable_set(:@round, game.operating_round(1))
    game.round.setup
    step = game.round.steps.find { |s| s.is_a?(Engine::Game::G22Mars::Step::AmusementPark) }
    hex = game.hex_by_id('D7')
    hex.lay(game.tile_by_id('4-0'))
    tile = game.tiles.find { |t| t.name == 'AAP' }
    rotation = step.legal_tile_rotations(park, hex, tile).first

    expect(step.actions(park)).to include('lay_tile')
    expect(step.available_hex(park, hex)).not_to be_nil
    expect(hex.tile.name).to eq('4')
    game.round.process_action(Engine::Action::LayTile.new(park, tile: tile, hex: hex, rotation: rotation))

    expect(hex.tile).to eq(tile)
    expect(park).to be_closed
  end

  context 'with Government Decision' do
    let(:seed) { 17_754 }

    it 'operates from the new home when a revolt affects the original home' do
      start
      game.place_home_token(corp)
      original_home = corp.tokens.first.city
      new_home = game.hex_by_id('E6').tile.cities.first
      game.move_colony!(give('GD'), corp.tokens.first, new_home)
      place(original_home, :convict, game.corporations.last)

      revolt
      game.instance_variable_set(:@round, game.operating_round(1))
      game.round.setup

      expect(game.revolting?(original_home)).to be(true)
      expect(corp.tokens.first.city).to be(new_home)
      expect(game.blocked_by_revolt?(corp)).to be(false)
      expect(game.round.active_step).to be_a(Engine::Game::G22Mars::Step::TradeShares)
    end

    it 'does not block a corporation for a revolt at the new location of its home token' do
      start
      game.place_home_token(corp)
      destination = station('D5')
      place(destination, :convict, game.corporations.last)
      game.move_colony!(give('GD'), corp.tokens.first, destination)

      revolt
      expect(game.blocked_by_revolt?(corp)).to be(false)
    end

    it 'allows a normal colony when moving the home opens the first reachable slot' do
      start
      game.place_home_token(corp)
      game.buy_train(corp, game.depot.upcoming.first, :free)
      decision = give('GD')
      home = game.tiles.find { |tile| tile.name == 'M3' }
      clusters = game.tiles.find { |tile| tile.name == 'CC3' }
      clusters.rotate!(3)
      game.hex_by_id('C8').lay(home)
      game.hex_by_id('C6').lay(clusters)

      round = game.operating_round(1)
      game.instance_variable_set(:@round, round)
      round.setup
      3.times { round.process_action(Engine::Action::Pass.new(corp)) }
      expect(round.actions_for(corp)).not_to include('place_token')

      use(decision, 'D9:0:0')
      round.process_action(Engine::Action::Choose.new(corp, choice: home.cities.first.id))
      expect(round.actions_for(corp)).to include('place_token')
      city = clusters.cities.last
      round.process_action(Engine::Action::PlaceToken.new(corp, city: city, slot: 0, token_type: :miner))
      expect(city).to be_tokened_by(corp)
      expect(round.actions_for(corp)).not_to include('place_token')
    end

    it 'offers Government Decision during colony placement and moves an owned colony' do
      start
      city = station('D5')
      token = place(city, :miner)
      tile = game.tiles.find { |t| t.name == 'CC3' }
      tile.rotate!(3)
      game.hex_by_id('E6').lay(tile)
      decision = give('GD')
      operate
      expect(chooser.choices_ability(decision)).not_to have_key('D5:0:0')

      dividend = Engine::Game::G22Mars::Step::Dividend.new(game, game.round)
      game.round.steps << dividend
      dividend.pass!
      expect(chooser.choices_ability(decision)).to have_key('D5:0:0')

      use(decision, 'D5:0:0')
      expect(chooser.choices.values).to include('H5 S', 'H5 N')
      destination = tile.cities.first.id
      expect(chooser.choices[destination]).to eq('E6 N')
      game.round.process_action(Engine::Action::Choose.new(corp, choice: destination))
      expect(token.hex.id).to eq('E6')
      expect(decision).to be_closed
    end
  end

  it 'allows only the operating corporation to attach a hyperdrive and keeps it with the train on sale' do
    start
    other = game.corporations[1]
    game.par_corporation(other, game.stock_market.par_prices.last)
    game.share_pool.buy_shares(player, other.presidents_share)
    game.take_charter_card!(other)
    drive = give('PH')
    train, other_train = game.depot.upcoming.take(2)
    game.buy_train(corp, train, :free)
    game.buy_train(other, other_train, :free)
    operate

    expect(chooser.choices_ability(drive).keys).to eq([train.id])
    expect { use(drive, other_train.id) }.to raise_error(Engine::GameError, /Invalid choice/)
    use(drive, train.id)
    game.buy_train(other, train, 1)
    expect(drive.owner).to eq(other)
    expect(corp.companies).not_to include(drive)
    expect(game.hyperdrive?(train)).to be(true)
    other_train.operated = true
    expect(other.trains.map { |t| game.train_purchase_name(t) }).to contain_exactly('2 (used)', '2 + Hyperdrive')
  end

  it 'removes only an eligible depot train, and keeps an attached hyperdrive until rust' do
    start
    availability = give('TA')
    drive = give('PH')
    train = game.depot.upcoming.first
    game.buy_train(corp, train, :free)
    operate
    expect(chooser.choices_ability(availability).keys.grep(/^[2-5]-/).size).to eq(4)
    expect { use(availability, '8-0') }.to raise_error(Engine::GameError, /Invalid choice/)
    expect { use(availability, '5-0') }.to change { game.depot.upcoming.size }.by(-1)
    expect(availability).to be_closed
    use(drive, train.id)
    expect(game.hyperdrive?(train)).to be(true)
    expect(drive.revenue).to eq(0)
    revolt
    expect(drive).not_to be_closed
    game.rust(train)
    expect(drive).to be_closed
    expect(game.hyperdrive?(train)).to be(false)
  end

  context 'with both colony improvements' do
    let(:seed) { 17_754 }

    it 'applies Paradise City to both C-C stops and the factory to one cluster, with an optional blocking slot' do
      start
      city = station('D5')
      place(city, :miner)
      paradise = give('PC')
      factory = give('RF')
      operate
      expect(chooser.choices_ability(paradise)).not_to have_key('D5')
      use(paradise, 'E6')
      expect(game.hex_by_id('E6').tile.cities.map { |stop| game.card_bonus(corp, stop) }).to eq([10, 10])
      expect(chooser.choices_ability(factory).keys).to include("#{city.id} slot", "#{city.id} under")
      expect { use(factory, "#{city.id} slot") }.to change(city, :available_slots).by(-1)
      expect(game.card_bonus(corp, city)).to eq(10)
      expect(factory).to be_closed
      expect(paradise).to be_closed
    end

    it 'lets a factory share a slot and adds Labor Transports only for its owner until revolt' do
      start
      city = station('D5')
      place(city, :miner)
      factory = give('RF')
      labor = give('LT')
      operate
      expect { use(factory, "#{city.id} under") }.not_to change(city, :available_slots)
      use(labor, "assign #{corp.id}")
      game.round.labor_transports = true
      game.use_labor_transports!(corp, [double(visited_stops: [city])])
      expect(labor.revenue).to eq(0)
      expect(game.card_bonus(corp, city)).to eq(20)
      expect(game.card_bonus(game.corporations.last, city)).to eq(10)
      revolt
      expect(labor).to be_closed
      expect(game.card_bonus(corp, city)).to eq(10)
    end
  end

  context 'with three players and five compatible permits' do
    let(:players) { %w[A B C] }
    let(:seed) { 1_081_901 }

    it 'extends a train through the park and earns Labor Transports on all three improved stops' do
      start
      factory_tile, paradise_tile = game.tiles.select { |tile| tile.name == 'M3' }.first(2)
      game.hex_by_id('D5').lay(factory_tile)
      game.hex_by_id('D9').lay(paradise_tile)
      factory_city = factory_tile.cities.first
      paradise_city = paradise_tile.cities.first
      place(factory_city, :convict, game.corporations.last)
      place(paradise_city, :normal)
      factory, park, paradise, labor, drive = %w[RF AAP PC LT PH].map { |id| give(id) }
      train = game.depot.upcoming.first
      game.buy_train(corp, train, :free)
      steps = Engine::Game::G22Mars::Step
      operate(steps::AmusementPark, steps::Track, steps::Route, steps::Dividend)

      use(factory, "#{factory_city.id} under")
      use(paradise, 'D9')
      use(park, "assign #{corp.id}")
      game.round.process_action(Engine::Action::Pass.new(corp))
      hex = game.hex_by_id('D7')
      tile = game.tiles.find { |t| t.name == 'AAP' }
      park_step = game.round.steps.grep(steps::AmusementPark).first
      rotation = park_step.legal_tile_rotations(park, hex, tile).find do |candidate|
        tile.rotate!(candidate)
        [0, 3].all? { |edge| tile.exits.include?(edge) }
      end
      game.round.process_action(Engine::Action::LayTile.new(park, tile: tile, hex: hex, rotation: rotation))
      stops = [factory_city, tile.towns.first, paradise_city]
      expect { route_for(train, *stops).revenue }.to raise_error(Engine::RouteTooLong)
      use(drive, train.id)
      use(labor, "assign #{corp.id}")

      game.round.process_action(Engine::Action::Pass.new(corp))
      use(labor, 'labor')
      use(labor, 'labor')
      unbonused_revenue = route_for(train, *stops).revenue
      expect(labor).not_to be_activated
      use(labor, 'labor')
      route = route_for(train, *stops)
      expect(route.visited_stops).to match_array(stops)
      game.round.process_action(Engine::Action::RunRoutes.new(corp, routes: [route]))
      expect(route.revenue).to eq(unbonused_revenue + 30)
      expect(labor).to be_activated

      revolt
      expect(labor).to be_closed
      expect(game.hyperdrive?(train)).to be(true)
      expect(route_for(train, *stops).revenue).to eq(unbonused_revenue - 40)
    end
  end

  it 'can show the last run of a rusted train through Paradise City without Labor Transports' do
    g = described_class.new(%w[A B C], seed: 105_100)
    city = g.hex_by_id('D9').tile.cities.first
    city.hex.assign!('PC')
    train = g.depot.upcoming.first
    g.rust(train)

    expect(g.company_by_id('LT')).to be_nil
    expect(g.card_bonus(g.train_owner(train), city)).to eq(10)
  end

  context 'with two players' do
    let(:players) { %w[A B] }
    let(:seed) { 5887 }

    it 'prices the last route in a stock round with Labor Transports assigned but unused' do
      start
      city = station('D5')
      place(city, :normal)
      give('LT', corp)
      game.place_paradise!(give('PC'), city.hex)
      train = game.depot.upcoming.first
      game.buy_train(corp, train, :free)
      route = route_for(train, city, game.edge_stops.fetch('outpost-C'))

      game.instance_variable_set(:@round, game.stock_round)
      expect(game.stop_revenues(route, route.visited_stops)).to match_array([50, 10])
    end

    it 'keeps unused Labor Transports income until revolt and stacks Paradise City with the VIP plan' do
      start
      city = station('D5')
      place(city, :normal)
      place(city, :tourist, game.corporations.last)
      stops = [city, game.edge_stops.fetch('outpost-C')]
      labor, paradise, vip, evacuation = %w[LT PC VEP TE].map { |id| give(id) }
      train = game.depot.upcoming.first
      game.buy_train(corp, train, :free)
      steps = Engine::Game::G22Mars::Step
      operate(steps::Track, steps::Route, steps::Dividend)
      use(labor, "assign #{corp.id}")
      2.times { game.round.process_action(Engine::Action::Pass.new(corp)) }
      use(labor, 'labor')
      route = route_for(train, *stops)
      expect { game.round.process_action(Engine::Action::RunRoutes.new(corp, routes: [route])) }
        .not_to change(labor, :revenue)
      expect(labor).not_to be_activated

      use(paradise, 'D5')
      revolt
      expect(labor).to be_closed
      operate
      use(vip, 'activate')
      expect(route_for(train, *stops).revenue).to eq(route.revenue + 20)
      use(evacuation, 'D5:0:1')
      expect(route_for(train, *stops).revenue).to eq(route.revenue)
    end
  end

  it 'lets a corporation pay for a revolt card with the proceeds of a share sale' do
    start
    place(station('D5'), :convict)
    riot = give('SR', corp)
    revolt
    corp.set_cash(10, game.bank)
    game.instance_variable_set(:@round, game.operating_round(1))
    round = game.round
    round.setup

    expect(round.actions_for(riot)).to be_empty
    round.process_action(Engine::Action::SellShares.new(corp, shares: [corp.ipo_shares.first]))
    expect { use(riot, 'D5:0:0 flip') }.to change(corp, :cash).by(-20)
    expect(riot).to be_closed
  end

  it 'offers a player’s unused revolt card as the last action of the turn' do
    start
    vip = give('VEP')
    (corp.companies + player.companies - [vip]).each(&:close!)
    revolt
    operate
    game.round.process_action(Engine::Action::Pass.new(corp))

    expect(game.round.active_step).to be_a(Engine::Game::G22Mars::Step::UseCards)
    use(vip, 'activate')
    expect(game.vip_evacuation).to be(vip)
    expect(game.round).to be_finished
  end

  it 'blocks a revolting home again when Tourist Evacuation removes the last tourist' do
    start
    game.place_home_token(corp)
    place(station(corp.coordinates), :convict, game.corporations.last)
    place(station('D5'), :tourist)
    evacuation = give('TE')
    revolt
    operate

    expect(game.blocked_by_revolt?(corp)).to be(false)
    use(evacuation, 'D5:0:0')
    expect(game.blocked_by_revolt?(corp)).to be(true)
  end

  it 'lets a blocked corporation clear its home before losing its turn' do
    start
    game.place_home_token(corp)
    place(station(corp.coordinates), :convict, game.corporations.last)
    forces = give('SFO')
    revolt
    game.instance_variable_set(:@round, game.operating_round(1))
    game.round.setup

    expect(game.blocked_by_revolt?(corp)).to be(true)
    use(forces, 'D9:0:1')
    expect(game.blocked_by_revolt?(corp)).to be(false)
    expect(game.round.active_step).to be_a(Engine::Game::G22Mars::Step::TradeShares)
  end

  it 'flips one revolt token or removes an entire cluster, charging each owner once' do
    start
    city = station('D5')
    token = place(city, :convict)
    other = place(city, :convict, game.corporations.last)
    riot = give('SR')
    forces = give('SFO', corp)
    revolt
    operate
    expect { use(riot, 'D5:0:0 flip') }.to change(player, :cash).by(-20)
    expect(token.type).to eq(:convict)
    expect(token.status).to be_nil
    expect { use(forces, 'D5:0:1') }.to change(corp, :cash).by(-20)
    expect(city.tokens.compact).to eq([token])
    expect(other.corporation.tokens).not_to include(other)
    expect(game.revolting?(city)).to be(false)
  end

  it 'lets only the restored convict owner run through a full revolting cluster for zero revenue' do
    start
    home = station('D9')
    destination = station('D5')
    tile = Engine::Tile.from_code('colony', :yellow, 'city=revenue:20,slots:2;path=a:0,b:_0;path=a:3,b:_0')
    game.hex_by_id('D7').lay(tile)
    city = tile.cities.first
    other = game.corporations.last
    game.place_home_token(corp)
    train = game.trains.find { |t| t.name == '3' }
    game.buy_train(corp, train, :free)
    place(city, :convict)
    place(city, :convict, other)
    riot = give('SR')

    revolt
    operate
    expect(game.graph.connected_nodes_by_token(corp, home)).not_to have_key(destination)
    expect { route_for(train, home, city, destination).revenue }.to raise_error(Engine::GameError, /Route is not connected/)
    use(riot, 'D7:0:0 flip')

    expect(city.blocks?(corp)).to be(false)
    expect(city.blocks?(other)).to be(true)
    expect(game.graph.connected_nodes_by_token(corp, home)).to have_key(destination)
    route = route_for(train, home, city, destination)
    expect(route.visited_stops).to contain_exactly(home, city, destination)
    expect(game.stop_revenues(route, route.visited_stops)[1]).to eq(0)
    expect(route.revenue).to eq(70)
  end

  it 'offers evacuation after revolt and lets the owner stop early after paying once' do
    start
    city = station('D5')
    3.times { |i| place(city, :tourist, game.corporations[i]) }
    evacuation = give('TE')
    vip = give('VEP')
    placement = Engine::Game::G22Mars::Step::Token.new(game, game.round)
    expect(placement.help).to include('convicts add 20c')
    revolt
    operate
    expect(placement.description).to eq('Place a Colony (M or T)')
    expect(placement.help).to include('tourists add 10c')
    expect(placement.help).not_to include('convicts')
    expect(game.show_map_legend?).to be_falsey
    use(vip, 'activate')
    expect(placement.help).to include('tourists add 20c')
    expect(game.show_map_legend?).to be(true)
    expect(game.map_legend.flatten).to include({ text: vip.name })
    expect(chooser.choices_ability(vip)).to be_empty
    expect(game.card_bonus(corp, city)).to eq(30)
    cash = player.cash
    use(evacuation, 'D5:0:0')
    game.round.process_action(Engine::Action::Choose.new(corp, choice: 'D5:0:1'))
    game.round.process_action(Engine::Action::Pass.new(corp))
    expect(game.card_bonus(corp, city)).to eq(10)
    expect(player.cash).to eq(cash - 20)
    expect(evacuation).to be_closed
  end
end
