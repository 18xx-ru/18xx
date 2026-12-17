# frozen_string_literal: true

require 'spec_helper'

describe Engine::Game::G22Mars::Game do
  let(:seed) { 1 }
  let(:players) { %w[A B C D] }
  let(:game) { described_class.new(players, seed: seed, optional_rules: [:fixed_map]) }
  let(:player) { game.players.first }

  it 'deals eligible mines, four revolt cards and one card per charter and player on either map' do
    [%w[A B], %w[A B C], %w[A B C D]].each do |names|
      g = described_class.new(names, seed: 7)
      expect(g.opening_permits.size).to eq(names.size)
      expect(g.opening_permits.none?(&:revolt?)).to be(true)
      expect(g.corporations.map { |c| c.companies.size }.uniq).to eq([1])
      expect(g.companies.count(&:revolt?)).to eq(4)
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
end
