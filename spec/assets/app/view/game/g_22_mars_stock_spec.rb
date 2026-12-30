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

end
