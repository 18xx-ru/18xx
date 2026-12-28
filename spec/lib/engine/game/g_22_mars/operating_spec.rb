# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G22Mars::Game do
  let(:game) { described_class.new(%w[A B C], seed: 105_100) }
  let(:step) { Engine::Game::G22Mars::Step }
  let(:corporation) { game.corporation_by_id('SMC') }
  let(:other) { game.corporation_by_id('TRE') }

  def start(corp, price)
    game.par_corporation(corp, game.stock_market.par_prices.find { |par| par.price == price })
    game.share_pool.buy_shares(game.players.first, corp.presidents_share)
    game.place_home_token(corp)
    game.take_charter_card!(corp)
  end

  def operate(*steps)
    round = Engine::Round::Operating.new(game, steps, round_num: 1)
    game.instance_variable_set(:@round, round)
    round.setup
    round
  end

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

  it 'requires a route, pays 20% per share, and forces a dividend at 35c' do
    start(corporation, 90)
    game.stock_market.move(corporation, [7, 0])
    city = station('C14', [0], 20)
    route = route_for('2', [city, game.edge_stops.fetch('outpost-A')])
    round = operate(step::SpecialChoose, step::Track, step::Route, step::Dividend)
    round.process_action(Engine::Action::Pass.new(corporation))
    expect { round.process_action(Engine::Action::RunRoutes.new(corporation, routes: [])) }.to raise_error(Engine::GameError)
    [{ extra_revenue: 0.5 }, { subsidy: 0.5 }].each do |amount|
      action = Engine::Action::RunRoutes.new(corporation, routes: [route], **amount)
      expect { round.process_action(action) }.to raise_error(Engine::GameError, /No additional revenue/)
    end
    round.process_action(Engine::Action::RunRoutes.new(corporation, routes: [route]))
    expect(round.active_step.dividend_types).to eq([:payout])
    expect(round.active_step.share_price_change(corporation, 70)[:share_times]).to eq(2)
    expect { round.process_action(Engine::Action::Dividend.new(corporation, kind: 'payout')) }
      .to change { corporation.owner.cash }.by(8).and change(corporation, :cash).by(32)
    expect(corporation.share_price.price).to eq(40)
  end

  it 'skips a blockaded operator exactly once and continues with the next corporation' do
    start(corporation, 90)
    start(other, 60)
    home = station('C14', [0], 20)
    home.place_token(other, other.find_token_by_type(:convict), free: true, check_tokenable: false)
    game.revolt_colonies!
    round = operate(step::Revolt, step::TradeShares)
    expect(corporation.share_price.price).to eq(80)
    expect(round.current_entity).to be(other)
    expect(round.actions_for(other)).to include('sell_shares')
  end

  it 'finishes at the end of the current OR when a share reaches 300c' do
    start(corporation, 90)
    start(other, 60)
    game.stock_market.move(corporation, [0, 12])
    game.new_operating_round
    operate(step::TradeShares)
    game.stock_market.move_right(corporation)
    game.process_action(Engine::Action::Pass.new(corporation)).maybe_raise!
    expect(game.finished).to be_falsey
    expect(game.game_ending_description).to eq('Company hit max stock value - Game ends after OR 1')
    game.process_action(Engine::Action::Pass.new(other)).maybe_raise!
    expect(game.finished).to be(true)
    expect(game.game_end_reason).to eq(:stock_market)
    expect(game.game_ending_description).to eq('Company hit max stock value')
    expect(game.game_timeline.current_cell.type).to eq(:End)
  end

  it 'marks revolt draws on the timeline only as they happen' do
    game.instance_variable_set(:@revolt_round, 6)
    draws = lambda do
      game.game_timeline.rows.first.select { |cell| cell.type == :OR }.map(&:value).compact
    end
    expect(game.game_timeline.current_cell.type).to eq(:PRE)
    expect(draws.call).to eq(%w[✘/✔ ✘/✔ ✘/✔ ✔])
    game.new_operating_round while game.or < 5
    expect(draws.call).to eq(%w[✘ ✘/✔ ✘/✔ ✔])
    game.new_operating_round
    expect(draws.call).to eq(%w[✘ ✔ — —])
  end

  it 'runs six priority auctions and eleven operating rounds even if nobody starts a corporation' do
    3.times { game.process_action(Engine::Action::Pass.new(game.current_entity)).maybe_raise! }
    6.times do |index|
      expect(game.game_timeline.current_cell.label).to eq("SR #{index + 1}")
      3.times { game.process_action(Engine::Action::BlindBid.new(game.current_entity, bids: [0])).maybe_raise! }
      3.times { game.process_action(Engine::Action::Pass.new(game.current_entity)).maybe_raise! }
    end
    expect(game.or).to eq(11)
    expect(game.revolt_happened?).to be(true)
    expect(game.finished).to be(true)
    expect(game.game_end_reason).to eq(:fixed_round)
    expect(game.game_timeline.current_cell.type).to eq(:End)
  end
end
