# frozen_string_literal: true

require 'spec_helper'
require 'view/game/round/stock'
require 'view/game/train_schedule'
require 'view/game/issue_shares'

describe '22Mars share trading' do
  let(:game) { Engine::Game::G22Mars::Game.new(%w[A B C], seed: 1) }
  let(:nodes) { [] }

  def render(component)
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      node = [tag, props, children]
      nodes << node
      node
    end
    allow(component).to receive(:process_action) { |action| game.round.process_action(action) }
    component.render
  end

  before do
    game.players.size.times { game.process_action(Engine::Action::Pass.new(game.current_entity)).maybe_raise! }
  end

  it 'gives each player a fresh bid input, even when passing the device to the next player' do
    game.singleton_class.send(:public, :show_ipo_rows?, :hand_companies_for_stock_round)
    game.players.dup.each do |player|
      nodes.clear
      render(View::Game::Round::Stock.new(nil, game: game, last_player: player))
      expect(nodes.map(&:first)).to include(View::Game::BlindBid)
      expect(nodes).to include([:div, { key: "blind-bid-#{player.id}" }, anything])
      game.process_action(Engine::Action::BlindBid.new(player, bids: [0])).maybe_raise!
    end
  end

  it 'identifies each share source and transfers the price to the selected charter' do
    buyer, seller = game.corporations
    [buyer, seller].zip(game.players).each_with_index do |(corp, player), i|
      game.par_corporation(corp, game.stock_market.par_prices[i])
      game.share_pool.buy_shares(player, corp.presidents_share)
      game.take_charter_card!(corp)
    end
    seller.ipo_shares.first.transfer(game.share_pool)
    round = Engine::Round::Operating.new(game, [Engine::Game::G22Mars::Step::TradeShares])
    game.instance_variable_set(:@round, round)
    round.setup
    render(View::Game::IssueShares.new(nil, game: game))
    labels = nodes.map { |_, props, children| children || props }
    expect(labels).to include('Redeem', 'Sell', "1 #{seller.name} from Market (80c)")
    button = nodes.find { |node| node.last == "1 #{seller.name} from Treasury (80c)" }
    expect { button[1][:on][:click].call }.to change(seller, :cash).by(80)
    expect(buyer.percent_of(seller)).to eq(20)
  end
end
