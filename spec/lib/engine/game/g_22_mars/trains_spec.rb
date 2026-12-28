# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G22Mars::Game do
  let(:game) { described_class.new(%w[A B C], seed: 1) }
  let(:corporation) { game.corporations.first }
  let(:other) { game.corporations[1] }
  let(:ceo) { game.players.first }
  let(:other_ceo) { game.players[1] }

  def start(corp, owner, price = 90)
    par = game.stock_market.par_prices.find { |space| space.price == price }
    game.par_corporation(corp, par)
    game.share_pool.buy_shares(owner, corp.presidents_share)
    game.place_home_token(corp)
  end

  def train_round
    round = Engine::Round::Operating.new(game, [Engine::Game::G22Mars::Step::BuyTrain])
    game.instance_variable_set(:@round, round)
    round.setup
    round.active_step
  end

  def buy(train, price = train.price)
    game.round.process_action(Engine::Action::BuyTrain.new(corporation, train: train, price: price))
  end

  def sell(entity, shares)
    game.round.process_action(Engine::Action::SellShares.new(entity, shares: shares))
  end

  before do
    start(corporation, ceo)
    start(other, other_ceo, 60)
  end

  it 'requires a runnable train and only sells the first depot train at its listed price' do
    corporation.set_cash(400, game.bank)
    step = train_round
    first = game.depot.upcoming.first
    later = game.depot.upcoming.find { |train| train.name == '3' }

    expect(step.current_actions).to eq(['buy_train'])
    expect(step.buyable_trains(corporation)).to eq([first])
    expect { buy(later) }.to raise_error(Engine::GameError, /not available/)
    expect { buy(first, first.price - 1) }.to raise_error(Engine::GameError, /listed train price/)
    buy(first)

    expect(corporation.cash).to eq(290)
    expect(corporation.runnable_trains).to eq([first])
    expect(step.current_actions).to contain_exactly('buy_train', 'pass')
  end

  it 'honors the minimum intercorporate price and keeps an operated train unavailable for routes' do
    corporation.set_cash(111, game.bank)
    used = game.depot.upcoming.first
    game.buy_train(other, used, :free)
    step = train_round
    used.operated = true
    seller_cash = other.cash

    expect { buy(used, 0) }.to raise_error(Engine::GameError, /spend/)
    expect { buy(used, corporation.cash + 1) }.to raise_error(Engine::GameError, /spend/)
    buy(used, 1)

    expect(other.cash).to eq(seller_cash + 1)
    expect(corporation.trains).to eq([used])
    expect(corporation.runnable_trains).to be_empty
    expect(step.current_actions).not_to include('pass')
    buy(game.depot.min_depot_train)
    expect(corporation.runnable_trains.size).to eq(1)
  end

  it 'requires a runnable train from the same CEO when the depot is empty' do
    train = game.depot.upcoming.first
    game.buy_train(other, train, :free)
    game.depot.upcoming.dup.each { |t| game.depot.forget_train(t) }

    expect(game.must_buy_train?(corporation)).to be(false)
    other.owner = ceo
    step = train_round
    expect(step.current_actions).to eq(['buy_train'])
    expect(step.buyable_trains(corporation)).to eq([train])
    train.operated = true
    expect(game.must_buy_train?(corporation)).to be(false)
  end

  it 'reserves the last credit for a runnable train when the depot is empty' do
    used, fresh = game.depot.upcoming.first(2)
    other.owner = ceo
    [used, fresh].each { |train| game.buy_train(other, train, :free) }
    game.depot.upcoming.dup.each { |train| game.depot.forget_train(train) }
    corporation.set_cash(20, game.bank)
    step = train_round
    used.operated = true

    expect(step.spend_minmax(corporation, used)).to eq([1, 19])
    expect { buy(used, 20) }.to raise_error(Engine::GameError, /spend/)
    buy(used, 19)
    expect(step.current_actions).to eq(['buy_train'])
    buy(fresh, 1)
    expect(corporation.runnable_trains).to eq([fresh])
  end

  it 'ends the game when only one player remains solvent' do
    ceo.bankrupt = true
    expect(game.bankruptcy_limit_reached?).to be(false)
    other_ceo.bankrupt = true
    expect(game.bankruptcy_limit_reached?).to be(true)
  end

  it 'allows a purchase at the train limit only when it immediately rusts a train' do
    old_trains = game.depot.upcoming.first(4)
    old_trains.first(2).each { |train| game.buy_train(corporation, train, :free) }
    game.buy_train(other, old_trains.last, :free)
    corporation.set_cash(400, game.bank)
    step = train_round
    game.buy_train(corporation, old_trains[2], :free)

    expect(step.buyable_trains(corporation)).to be_empty
    game.depot.upcoming.take_while { |train| %w[2 3].include?(train.name) }.each do |train|
      game.depot.forget_train(train)
    end
    replacement = game.depot.min_depot_train
    game.phase.next!

    expect(step.buyable_trains(corporation)).to eq([replacement])
    buy(replacement)

    expect(game.phase.name).to eq('4')
    expect(old_trains.map(&:rusted)).to eq([true] * old_trains.size)
    expect(corporation.trains).to eq([replacement])
    expect(other.trains).to be_empty
  end

  it 'allows a third used train when the next depot purchase will rust it' do
    used = game.depot.upcoming.select { |t| t.name == '3' }.first(2) + [game.depot.upcoming.first]
    used.each { |train| game.buy_train(other, train, :free) }
    game.depot.upcoming.take_while { |t| t.name != '4' }.each { |t| game.depot.forget_train(t) }
    game.phase.next!
    corporation.set_cash(283, game.bank)
    step = train_round
    used.each do |train|
      train.operated = true
      buy(train, 1)
    end

    replacement = game.depot.min_depot_train
    expect(step.buyable_trains(corporation)).to eq([replacement])
    buy(replacement)
    expect(used.last.rusted).to be(true)
    expect(corporation.runnable_trains).to eq([replacement])
    expect(corporation.trains.size).to eq(3)
  end

  it 'stops emergency sales as soon as the corporation can pay for the depot train' do
    corporation.set_cash(0, game.bank)
    ceo.set_cash(0, game.bank)
    step = train_round
    train = game.depot.min_depot_train
    shares = corporation.ipo_shares.first(2)

    expect(step.issuable_shares(corporation).map(&:percent)).to eq([20, 40])
    expect(game.emergency_issuable_cash(corporation)).to eq(180)
    sell(corporation, shares)
    expect(step.issuable_shares(corporation)).to be_empty
    expect(ceo.cash).to eq(0)
    buy(train)
    expect(corporation.cash).to eq(70)
  end

  it 'keeps the original operating order when an emergency sale changes the next corporation’s price' do
    third = game.corporations[2]
    start(third, game.players.last, 60)
    corporation.set_cash(0, game.bank)
    investment = other.ipo_shares.first
    investment.transfer(corporation)
    train_round

    expect(game.round.entities).to eq([corporation, other, third])
    sell(corporation, investment)
    expect(other.share_price.price).to be < third.share_price.price
    expect(game.round.entities).to eq([corporation, other, third])
  end

  it 'counts investments toward emergency cash and stops at the last required sale' do
    corporation.set_cash(60, game.bank)
    corporation.ipo_shares.drop(1).each { |share| share.transfer(game.share_pool) }
    investment = other.ipo_shares.first
    investment.transfer(corporation)
    train_round

    expect(game.emergency_issuable_cash(corporation)).to eq(90)
    corporation.set_cash(0, game.bank)
    expect(game.emergency_issuable_cash(corporation)).to eq(150)
    sell(corporation, investment)
    expect(game.emergency_issuable_cash(corporation)).to eq(90)
    sell(corporation, corporation.ipo_shares.first)
    expect(corporation.cash).to eq(150)
    expect(game.emergency_issuable_cash(corporation)).to eq(0)
  end

  it 'makes the 320c renovated trains available after the final 8' do
    available = game.depot.upcoming
    black_trains = available.select { |train| train.name == '8' }.last(2)
    renovated = available.find { |train| train.name == '4R' }
    available.reject { |train| black_trains.include?(train) || train.name == '4R' }.each do |train|
      game.depot.forget_train(train)
    end
    4.times { game.phase.next! }
    corporation.set_cash(1700, game.bank)
    step = train_round

    buy(black_trains.first)
    expect(game.phase.name).to eq('8')
    expect(step.buyable_trains(corporation)).to eq([black_trains.last])
    buy(black_trains.last)
    expect(step.buyable_trains(corporation)).to eq([renovated])
    buy(renovated)
    expect(renovated.distance).to eq(4)
    expect(corporation.cash).to eq(60)
  end

  it 'sells treasury shares and corporate investments before the CEO sells shares and contributes the shortfall' do
    corporation.set_cash(0, game.bank)
    ceo.set_cash(0, game.bank)
    other_train = game.depot.upcoming.first
    game.buy_train(other, other_train, :free)
    game.stock_market.move(corporation, [4, 1])
    treasury = corporation.ipo_shares.first
    (corporation.ipo_shares - [treasury]).each { |share| share.transfer(game.share_pool) }
    investment, personal = other.ipo_shares.first(2)
    investment.transfer(corporation)
    personal.transfer(ceo)
    game.stock_market.move(other, [7, 0])
    step = train_round

    expect(step.can_sell?(ceo, personal.to_bundle)).to be(false)
    expect(game.emergency_issuable_cash(corporation)).to eq(95)
    sell(corporation, treasury)
    expect(step.can_sell?(ceo, personal.to_bundle)).to be(false)
    sell(corporation, investment)
    expect(corporation.cash).to eq(95)
    expect(step.can_sell?(ceo, personal.to_bundle)).to be(true)
    expect(step.buyable_trains(corporation)).to include(other_train)
    sell(ceo, personal)
    expect(step.buyable_trains(corporation)).not_to include(other_train)
    buy(game.depot.min_depot_train)

    expect(corporation.cash).to eq(0)
    expect(ceo.cash).to eq(20)
  end

  it 'can buy from another corporation after selling a treasury share for a mandatory train' do
    other_train = game.depot.upcoming.first
    game.buy_train(other, other_train, :free)
    corporation.set_cash(40, game.bank)
    step = train_round
    sell(corporation, corporation.ipo_shares.first)

    expect(corporation.cash).to eq(130)
    expect(step.buyable_trains(corporation)).to contain_exactly(game.depot.min_depot_train, other_train)
    buy(other_train, 50)

    expect(corporation.trains).to eq([other_train])
    expect(corporation.cash).to eq(80)
  end

  it 'requires a legal share sale even when it cannot cover the cost of a train' do
    corporation.set_cash(0, game.bank)
    ceo.set_cash(0, game.bank)
    corporation.ipo_shares.each { |share| share.transfer(game.share_pool) }
    share = other.ipo_shares.first
    share.transfer(ceo)
    step = train_round

    expect(step.current_actions).not_to include('bankrupt')
    expect(game.can_go_bankrupt?(ceo, corporation)).to be(false)
    sell(ceo, share)
    expect(step.current_actions).to include('bankrupt')
    expect(game.can_go_bankrupt?(ceo, corporation)).to be(true)
  end

  it 'leaves a bankrupt corporation’s colonies in place and discards all of its shares' do
    corporation.set_cash(0, game.bank)
    ceo.set_cash(0, game.bank)
    corporation.ipo_shares.first.transfer(other_ceo)
    corporation.ipo_shares.each { |share| share.transfer(game.share_pool) }
    token = corporation.placed_tokens.first
    share_price = corporation.share_price
    step = train_round

    expect(step.current_actions).to include('bankrupt')
    game.round.process_action(Engine::Action::Bankrupt.new(corporation))

    expect(ceo.bankrupt).to be(true)
    expect(game.player_value(ceo)).to eq(0)
    expect(corporation).to be_closed
    expect(share_price.corporations).not_to include(corporation)
    expect(other_ceo.shares_of(corporation)).to be_empty
    expect(game.share_pool.shares_of(corporation)).to be_empty
    expect(token.city.tokens).to include(token)
    expect(game.current_entity).to be(other)
  end

  it 'protects the train-buying corporation’s CEO during fundraising and transfers control after bankruptcy' do
    corporation.set_cash(0, game.bank)
    ceo.set_cash(0, game.bank)
    personal = corporation.ipo_shares.first
    personal.transfer(ceo)
    corporation.ipo_shares.first(2).each { |share| share.transfer(other_ceo) }
    corporation.ipo_shares.first.transfer(game.share_pool)
    step = train_round

    expect(step.can_sell?(ceo, personal.to_bundle)).to be(false)
    expect(step.current_actions).to include('bankrupt')
    game.round.process_action(Engine::Action::Bankrupt.new(corporation))

    expect(ceo.bankrupt).to be(true)
    expect(corporation.owner).to be(other_ceo)
    expect(game.current_entity).to be(corporation)
    buy(game.depot.min_depot_train)
    expect(corporation.trains.size).to eq(1)
  end

  context 'with two players' do
    let(:game) { described_class.new(%w[A B], seed: 1) }

    it 'allows a runnable intercorporate train to avoid emergency fundraising' do
      train = game.depot.upcoming.first
      game.buy_train(other, train, :free)
      step = train_round
      corporation.set_cash(20, game.bank)
      ceo.set_cash(200, game.bank)

      expect(game.depot.upcoming.count { |upcoming| upcoming.name == '2' }).to eq(4)
      expect(step.current_actions).to contain_exactly('buy_train', 'sell_shares')
      expect(step.buyable_trains(corporation)).to eq([train])
      expect { buy(game.depot.min_depot_train) }.to raise_error(Engine::GameError, /not available/)
      expect { buy(train, 21) }.to raise_error(Engine::GameError, /spend/)
      expect { buy(train, 20) }.not_to change(ceo, :cash)

      expect(corporation.runnable_trains).to eq([train])
      expect(corporation.cash).to eq(0)
      expect(step.issuable_shares(corporation)).to be_empty
    end
  end

  context 'with four players' do
    let(:game) { described_class.new(%w[A B C D], seed: 1) }

    it 'rusts a hyperdrive 5 and lets its former owner buy a renovated 4 with the exact CEO shortfall' do
      five = game.depot.upcoming.find { |train| train.name == '5' }
      game.buy_train(other, five, :free)
      drive = game.company_by_id('PH')
      game.attach_hyperdrive!(drive, five)
      last_eight = game.depot.upcoming.reverse.find { |train| train.name == '8' }
      game.depot.upcoming.take_while { |train| train != last_eight }.each { |train| game.depot.forget_train(train) }
      game.phase.next! until game.phase.name == '7'
      other.ipo_shares.each { |share| share.transfer(game.share_pool) }
      train_round
      corporation.set_cash(last_eight.price, game.bank)
      other.set_cash(100, game.bank)
      other_ceo.set_cash(220, game.bank)

      buy(last_eight)
      expect(five.rusted).to be(true)
      expect(drive).to be_closed
      expect(game.current_entity).to be(other)
      expect(game.must_buy_train?(other)).to be(true)
      expect(game.can_go_bankrupt?(other_ceo, other)).to be(false)

      renovated = game.depot.min_depot_train
      expect(renovated.name).to eq('4R')
      game.round.process_action(Engine::Action::BuyTrain.new(other, train: renovated, price: 320))
      expect(other.runnable_trains).to eq([renovated])
      expect(game.hyperdrive?(renovated)).to be(false)
      expect([other.cash, other_ceo.cash]).to eq([0, 0])
    end

    it 'replaces exactly one train at the limit and rusts the same type at other corporations' do
      three, other_three = game.depot.upcoming.select { |train| train.name == '3' }.first(2)
      four, other_four = game.depot.upcoming.select { |train| train.name == '4' }.first(2)
      third = game.corporations[2]
      start(third, game.players[2], 70)
      [three, four, other_four].each { |train| game.buy_train(corporation, train, :free) }
      game.buy_train(third, other_three, :free)
      game.depot.upcoming.take_while { |train| train.name != '5' }.each { |train| game.depot.forget_train(train) }
      2.times { game.phase.next! }
      corporation.set_cash(800, game.bank)
      step = train_round
      replacement = game.depot.min_depot_train

      expect(replacement.name).to eq('5')
      expect(step.buyable_trains(corporation)).to eq([replacement])
      buy(replacement)

      expect(game.phase.name).to eq('5')
      expect(corporation.trains).to contain_exactly(four, other_four, replacement)
      expect([three.rusted, other_three.rusted]).to eq([true, true])
      expect(third.trains).to be_empty
      expect(step.buyable_trains(corporation)).to be_empty
    end

    it 'reserves the last train slot for a runnable train during emergency buying' do
      own_trains = game.depot.upcoming.first(2)
      own_trains.each { |train| game.buy_train(corporation, train, :free) }
      used, unused = game.depot.upcoming.first(2)
      [used, unused].each { |train| game.buy_train(other, train, :free) }
      corporation.set_cash(10, game.bank)
      step = train_round
      (own_trains + [used]).each { |train| train.operated = true }

      expect(step.current_actions).to contain_exactly('buy_train', 'sell_shares')
      expect(step.buyable_trains(corporation)).to eq([unused])
      expect { buy(used, 1) }.to raise_error(Engine::GameError, /not available/)
      buy(unused, 1)

      expect(corporation.trains).to contain_exactly(*own_trains, unused)
      expect(corporation.runnable_trains).to eq([unused])
      expect(other.trains).to eq([used])
    end
  end
end
