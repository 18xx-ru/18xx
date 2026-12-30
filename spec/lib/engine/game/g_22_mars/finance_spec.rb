# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G22Mars::Game do
  let(:game) { described_class.new(%w[A B C], seed: 1) }
  let(:corporation) { game.corporations.first }
  let(:other) { game.corporations[1] }
  let(:buyer) { game.players.first }
  let(:seller) { game.players[1] }

  def act(action)
    game.process_action(action)
    raise game.exception if game.exception
  end

  def bid(*amounts)
    amounts.each { |amount| act(Engine::Action::BlindBid.new(game.current_entity, bids: [amount])) }
  end

  def start(corp, player, price = 60)
    par = game.stock_market.par_prices.find { |p| p.price == price }
    game.par_corporation(corp, par)
    game.share_pool.buy_shares(player, corp.presidents_share)
    game.take_charter_card!(corp)
  end

  def enter_round(round)
    game.instance_variable_set(:@round, round)
    round.setup
  end

  def trade_shares
    enter_round(Engine::Round::Operating.new(game, [Engine::Game::G22Mars::Step::TradeShares]))
  end

  before do
    game.players.size.times { act(Engine::Action::Pass.new(game.current_entity)) }
  end

  it 'conceals the initial priority cards and settles all bids together, then breaks ties by actual payment' do
    player, second, third = game.players
    initial = player.cash
    expect(game.player_card_rows(player).last).to eq('Hidden')
    bid(5, 0)
    expect(player.cash).to eq(initial)
    expect(game.log.map(&:message).join).not_to include('bids 5c')
    bid(10)
    expect(game.players).to eq([third, player, second])
    expect(game.players.map(&:cash)).to eq([initial - 10, initial - 5, initial])
    expect(game.players.map { |p| game.player_card_rows(p).last }).to eq(%w[1 2 3])
    enter_round(game.stock_round)
    bid(2, 1, 0)
    expect(game.players).to eq([third, player, second])
    expect(game.players.map(&:cash)).to eq([initial - 12, initial - 6, initial])
    expect(game.current_entity).to be(third)
  end

  it 'resumes priority bidding after a reload and settles the same amounts' do
    bid(5, 12)
    replay = game.clone(game.raw_actions.dup).maybe_raise!
    expect(replay.current_entity.id).to eq(game.current_entity.id)
    expect(replay.players.map(&:cash)).to eq(game.players.map(&:cash))

    bid(10)
    replay.process_action(Engine::Action::BlindBid.new(replay.current_entity, bids: [10])).maybe_raise!
    expect(replay.players.map(&:id)).to eq(game.players.map(&:id))
    expect(replay.players.map(&:cash)).to eq(game.players.map(&:cash))
  end

  it 'runs a programmed share pass after revealing the priority order and replays it once' do
    act(Engine::Action::ProgramSharePass.new(buyer, unconditional: true))
    bid(10, 0)
    action = Engine::Action::BlindBid.new(game.current_entity, bids: [0])
    game.process_action(action, add_auto_actions: true).maybe_raise!

    expect(action.auto_actions.map(&:entity)).to eq([buyer])
    expect(action.auto_actions.first).to be_a(Engine::Action::Pass)
    expect(game.current_entity).not_to be(buyer)
    replay = game.clone(game.raw_actions).maybe_raise!
    expect(replay.current_entity.id).to eq(game.current_entity.id)
    expect(replay.players.map(&:cash)).to eq(game.players.map(&:cash))
  end

  it 'rejects bids outside the player’s available cash' do
    expect { bid(buyer.cash + 1) }.to raise_error(Engine::GameError, /available cash/)
  end

  it 'charges the price of one share, floats, places the home token and hands the card to the CEO' do
    bid(10, 5, 0)
    card = corporation.companies.first
    buyer.set_cash(60, game.bank)
    prices = game.round.active_step.get_par_prices(buyer, corporation)
    expect(prices.map(&:price)).to eq([60])
    act(Engine::Action::Par.new(buyer, corporation: corporation, share_price: prices.first))
    expect(corporation.cash).to eq(60)
    expect(corporation).to be_floated
    expect(corporation.tokens.first.used).to be(true)
    expect(corporation.owner).to be(buyer)
    expect(card.owner).to be(buyer)
    expect(buyer.cash).to eq(0)
    expect(buyer.percent_of(corporation)).to eq(20)
    expect(game.current_entity).to be(seller)
  end

  context 'when a new home blocks an existing network' do
    let(:game) { described_class.new(%w[A B C D], seed: 105_100) }

    it 'closes the route through D11 as soon as NWC floats' do
      start(corporation, seller)
      game.place_home_token(corporation)
      game.hex_by_id('D9').lay(game.tile_by_id('M3-0'))
      tile = game.tile_by_id('M2-0')
      tile.rotate!(3)
      game.hex_by_id('D11').lay(tile)
      bid(0, 0, 0, 0)

      beyond = game.hex_by_id('E12')
      expect(game.graph.connected_hexes(corporation)).to have_key(beyond)
      nwc = game.corporation_by_id('NWC')
      act(Engine::Action::Par.new(buyer, corporation: nwc, share_price: game.stock_market.par_prices.first))
      expect(game.graph.connected_hexes(corporation)).not_to have_key(beyond)
    end
  end

  it 'permits two purchases in red from mixed sources and prevents purchasing a corporate investment' do
    start(corporation, seller)
    start(other, seller)
    corporation.ipo_shares.first.transfer(game.share_pool)
    other.ipo_shares.first.transfer(corporation)
    game.stock_market.move(corporation, [7, 0])
    bid(10, 5, 0)

    step = game.round.active_step
    expect(step.can_buy?(buyer, corporation.shares_of(other).first.to_bundle)).to be(false)
    cash = buyer.cash
    act(Engine::Action::BuyShares.new(buyer, shares: game.share_pool.shares_of(corporation).first))
    expect(game.current_entity).to be(buyer)
    expect(step.can_buy?(buyer, other.ipo_shares.first.to_bundle)).to be(false)
    act(Engine::Action::BuyShares.new(buyer, shares: corporation.ipo_shares.first))
    expect(buyer.cash).to eq(cash - 70)
    expect(corporation.cash).to eq(95)
    expect(game.current_entity).to be(seller)
  end

  it 'requires a 40% successor to sell a CEO share and pays the old price before dropping each share' do
    start(corporation, buyer, 90)
    corporation.ipo_shares.first.transfer(buyer)
    corporation.ipo_shares.first.transfer(seller)
    bid(10, 5, 0)
    expect(game.sellable_bundles(buyer, corporation).map(&:percent)).to eq([20])
    corporation.ipo_shares.first.transfer(seller)
    bundle = game.sellable_bundles(buyer, corporation).max_by(&:price)
    cash = buyer.cash
    act(Engine::Action::SellShares.new(buyer, shares: bundle.shares))
    expect(buyer.cash).to eq(cash + 180)
    expect(corporation.share_price.price).to eq(70)
    expect(corporation.presidents_share.owner).to be(seller)
    expect(game.share_pool.percent_of(corporation)).to eq(40)
    expect(game.round.active_step.can_buy?(buyer, corporation.ipo_shares.first.to_bundle)).to be(false)
    expect(game.round.active_step.can_buy?(buyer, game.share_pool.shares_of(corporation).first.to_bundle)).to be(false)
  end

  it 'cannot put the CEO certificate into the market while keeping shares or sell one certificate twice' do
    start(corporation, buyer)
    2.times { corporation.ipo_shares.first.transfer(buyer) }
    2.times { corporation.ipo_shares.first.transfer(seller) }
    bid(10, 5, 0)
    regular = buyer.shares_of(corporation).last
    step = game.round.active_step

    expect(step.can_sell?(buyer, corporation.presidents_share.to_bundle)).to be(false)
    expect(step.can_sell?(buyer, Engine::ShareBundle.new([regular, regular]))).to be(false)
    expect(game.sellable_bundles(buyer, corporation).map(&:percent)).to eq([20, 40, 60])
  end

  it 'assesses the printed tax table for each corporation independently' do
    start(corporation, buyer)
    start(other, buyer)
    2.times { other.ipo_shares.first.transfer(buyer) }
    [10, 20, 40, 60].each do |tax|
      corporation.ipo_shares.first.transfer(buyer)
      expect(game.tax_due(buyer)).to eq(tax)
    end
  end

  it 'freezes the tax before emergency sales, limits sales to the shortfall and resumes with the first player' do
    start(corporation, seller)
    3.times { corporation.ipo_shares.first.transfer(seller) }
    seller.set_cash(5, game.bank)
    bid(10, 5, 0)
    expect(game.current_entity).to be(seller)
    expect(game.round.active_step.current_actions).to eq(['sell_shares'])
    expect(game.sellable_bundles(seller, corporation).map(&:percent)).to eq([20])
    act(Engine::Action::SellShares.new(seller, shares: seller.shares_of(corporation).last))
    expect(seller.cash).to eq(30)
    expect(game.current_entity).to be(buyer)
    expect(game.round.active_step.did_sell?(corporation, seller)).to be_truthy
  end

  it 'includes corporate portfolios when checking for a sold-out charter' do
    start(corporation, buyer)
    start(other, seller)
    corporation.ipo_shares.first.transfer(other)
    corporation.ipo_shares.each { |share| share.transfer(buyer) }
    bid(10, 5, 0)
    3.times { game.round.process_action(Engine::Action::Pass.new(game.current_entity)) }
    expect(game.round).to be_finished
    expect(corporation.share_price.price).to eq(70)
    expect(other.share_price.price).to eq(60)
  end

  it 'allows a corporation to invest in another charter once and sell the share in a later round' do
    start(corporation, buyer, 90)
    start(other, seller)
    trade_shares
    step = game.round.active_step
    purchase = step.redeemable_shares(corporation).first
    expect(purchase.owner).to be(other)
    cash = other.cash
    game.round.process_action(Engine::Action::BuyShares.new(corporation, shares: purchase.shares))
    expect(other.cash).to eq(cash + 60)
    expect(corporation.percent_of(other)).to eq(20)
    expect(game.current_entity).to be(other)

    trade_shares
    step = game.round.active_step
    game.bank.spend(100, corporation)
    expect(step.redeemable_shares(corporation)).to be_empty
    game.round.process_action(Engine::Action::SellShares.new(corporation, shares: corporation.shares_of(other)))
    expect(other.share_price.price).to eq(50)
    expect(game.current_entity).to be(other)
    expect(game.share_pool.percent_of(other)).to eq(20)
  end

  it 'counts sales of investments and own shares against the same voluntary limit' do
    start(corporation, buyer, 90)
    start(other, seller)
    corporation.ipo_shares.first.transfer(buyer)
    investment = other.ipo_shares.first
    investment.transfer(corporation)
    trade_shares
    step = game.round.active_step

    game.round.process_action(Engine::Action::SellShares.new(corporation, shares: [investment]))
    expect(step.issuable_shares(corporation).map(&:percent)).to eq([20])
    expect(step.redeemable_shares(corporation)).to be_empty
    game.round.process_action(Engine::Action::SellShares.new(corporation, shares: corporation.ipo_shares.first))
    expect(game.current_entity).to be(other)
    expect(game.issuable_shares(corporation)).not_to be_empty
  end

  it 'caps voluntary treasury sales by the CEO holding and keeps emergency sales available' do
    start(corporation, buyer, 90)
    corporation.ipo_shares.first.transfer(game.share_pool)
    trade_shares
    step = game.round.active_step
    expect(step.issuable_shares(corporation).map(&:percent)).to eq([20])
    expect(step.redeemable_shares(corporation).map(&:owner)).to eq([game.share_pool])
    game.round.process_action(Engine::Action::SellShares.new(corporation, shares: corporation.ipo_shares.first))
    expect(step.issuable_shares(corporation)).to be_empty
    expect(step.redeemable_shares(corporation)).to be_empty
    expect(game.issuable_shares(corporation).map(&:percent)).to eq([20, 40])
  end

  context 'with two players' do
    let(:game) { described_class.new(%w[A B], seed: 1) }

    it 'requires emergency liquidation before bankruptcy ends a two-player game' do
      start(corporation, buyer, 90)
      start(other, seller)
      investment = other.ipo_shares.first
      investment.transfer(buyer)
      corporation.ipo_shares.each { |share| share.transfer(game.share_pool) }
      corporation.set_cash(0, game.bank)
      buyer.set_cash(0, game.bank)
      game.place_home_token(corporation)
      token = corporation.placed_tokens.first
      market_space = corporation.share_price
      enter_round(Engine::Round::Operating.new(game, [Engine::Game::G22Mars::Step::BuyTrain]))

      expect(game.round.active_step.current_actions).not_to include('bankrupt')
      cash_after_sale = buyer.cash + investment.price
      act(Engine::Action::SellShares.new(buyer, shares: [investment]))
      expect(buyer.cash).to eq(cash_after_sale)
      expect(game.round.active_step.current_actions).to include('bankrupt')
      act(Engine::Action::Bankrupt.new(corporation))

      expect(corporation).to be_closed
      expect(token.city.tokens).to include(token)
      expect(market_space.corporations).not_to include(corporation)
      expect(buyer.cash).to eq(0)
      expect(game.player_value(buyer)).to eq(0)
      expect(game.finished).to be(true)
      expect(game.game_end_reason).to eq(:bankrupt)
    end
  end

  context 'with four players' do
    let(:game) { described_class.new(%w[A B C D], seed: 1) }

    it 'transfers a train-buying charter to a qualified CEO and closes the bankrupt player’s other charter' do
      start(corporation, buyer, 90)
      start(other, buyer)
      corporation.ipo_shares.first.transfer(buyer)
      corporation.ipo_shares.first(2).each { |share| share.transfer(seller) }
      corporation.ipo_shares.first.transfer(game.share_pool)
      other.ipo_shares.first.transfer(game.players[2])
      other_train = game.depot.min_depot_train
      game.buy_train(other, other_train, :free)
      corporation.set_cash(0, game.bank)
      buyer.set_cash(0, game.bank)
      seller_cash = seller.cash
      enter_round(Engine::Round::Operating.new(game, [Engine::Game::G22Mars::Step::BuyTrain]))

      expect(game.round.active_step.current_actions).to include('bankrupt')
      act(Engine::Action::Bankrupt.new(corporation))

      expect(game.player_value(buyer)).to eq(0)
      expect(other).to be_closed
      expect(other_train.buyable).to be(false)
      expect(game.players[2].shares_of(other)).to be_empty
      expect(corporation.presidents_share.owner).to be(seller)
      expect(corporation.share_price.price).to eq(70)
      expect(game.current_entity).to be(corporation)
      depot_train = game.depot.min_depot_train
      act(Engine::Action::BuyTrain.new(corporation, train: depot_train, price: depot_train.price))
      expect(corporation.trains).to eq([depot_train])
      expect(seller.cash).to eq(seller_cash - depot_train.price)
    end
  end
end
