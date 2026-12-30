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
end
