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
end
