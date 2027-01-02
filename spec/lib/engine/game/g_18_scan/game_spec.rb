# frozen_string_literal: true

require 'spec_helper'

module Engine
  describe Game::G18Scan::Game do
    subject(:game) { described_class.new(%w[A B C], seed: 1) }

    def act(type, **args)
      game.process_action(type.new(game.current_entity, **args)).maybe_raise!
    end

    def buy(id)
      company = game.company_by_id(id)
      act(Action::Bid, company: company, price: company.value)
    end

    def position(action)
      Game.load(File.join(FIXTURES_DIR, '18Scan', '18004.json'), at_action: action, strict: true).maybe_raise!
    end

    it 'reserves the first K100 position for SJ without opening it' do
      expect(game.sj.share_price.price).to eq(100)
      expect(game.sj.ipoed).to be_falsey
      expect(game.sj).not_to be_floated
      g = position(152)
      expect(g.sj.share_price.corporations.first).to eq(g.sj)
      expect(g.sj.share_price.corporations.count(g.sj)).to eq(1)
    end

    it 'allows a 70% limit only with the two-player option' do
      two = described_class.new(%w[A B], optional_rules: [:two_player_share_limit])
      expect(two.sj.max_ownership_percent).to eq(70)
      expect(described_class.new(%w[A B]).sj.max_ownership_percent).to eq(60)
      expect(game.sj.max_ownership_percent).to eq(60)
    end

    it 'separates the bid from starting capital and gives priority to the first passer after the winning bid' do
      act(Action::Bid, price: 0)
      act(Action::Bid, price: 5)
      2.times { act(Action::Pass) }
      buy('1')
      expect(game.current_entity.name).to eq('C')
      minor = game.minor_by_id('1')
      expect([minor.cash, minor.owner.cash, minor.tokens.first.hex.id]).to eq([260, 335, 'G4'])
      3.times { act(Action::Pass) }
      expect(game.round).to be_operating
      expect(game.current_entity).to eq(minor)
      expect(game.buyable_bank_owned_companies.size).to eq(5)
      act(Action::Pass)
      expect([minor.cash, minor.owner.cash]).to eq([260, 345])
    end

    [1, 485].each do |price|
      it "rejects a bid of K#{price}" do
        expect { act(Action::Bid, price: price) }.to raise_error(GameError, /increments/)
      end
    end

    it 'forces a purchase if nobody opens, pays two rounds of income and permits later purchases' do
      3.times { act(Action::Pass) }
      buy('Ferry')
      expect(game.turn).to eq(2)
      expect(game.current_entity.cash).to eq(520)
      expect(game.can_par?(game.corporation_by_id('DSB'), game.current_entity)).to be(false)
      act(Action::BuyCompany, company: game.company_by_id('SJS'), price: 180)
      dsb = game.corporation_by_id('DSB')
      act(Action::Par, corporation: dsb, share_price: game.stock_market.par_prices.first)
      expect([dsb.cash, dsb.owner.cash, dsb.tokens.first.hex.id]).to eq([200, 340, 'F3'])
      act(Action::BuyCompany, company: game.company_by_id('2'), price: 220)
      expect(game.minor_by_id('2').cash).to eq(220)
    end

    it 'pays the private owner for a bonus token and closes only after the last sale' do
      before = position(38)
      after = position(39)
      company = after.company_by_id('Ferry')
      expect(company.owner.cash).to eq(before.company_by_id('Ferry').owner.cash + 20)
      expect(after.minor_by_id('2')).to be_assigned('Ferry')
      expect(company).not_to be_closed
      expect(position(62).company_by_id('Ferry')).to be_closed
    end

    it 'allows a free SJS lay and charges for a later upgrade' do
      expect(position(48).corporation_by_id('DSB').cash).to eq(200)
      expect(position(48).hex_by_id('F3').tile.upgrades.sum(&:cost)).to eq(40)
    end

    it 'pays the normal run plus K80, without consuming the regular run' do
      before = position(97)
      expect(before.active_step.choices.keys).to eq(%w[place skip])
      after = position(99)
      minor = after.minor_by_id('1')
      expect(minor.cash).to eq(before.minor_by_id('1').cash + 75)
      expect(minor.owner.cash).to eq(before.minor_by_id('1').owner.cash + 75)
      expect(minor.tokens.last.hex.id).to eq('E6')
      expect(after.destination(minor)).not_to be_assigned(minor)
      expect(after.active_step).to be_an_instance_of(Step::Route)
      expect(after.route_trains(minor)).not_to be_empty
    end

    it 'pays K40 each without trains when the owner declines the free station' do
      g = position(97)
      minor = g.current_entity
      g.depot.reclaim_train(minor.trains.first)
      expect do
        g.process_action(Action::Choose.new(minor, choice: 'skip')).maybe_raise!
      end.to change(minor, :cash).by(40).and change(minor.owner, :cash).by(40)
      expect(minor.next_token.price).to eq(40)
    end

    it 'suspends a corporation without a successor and leaves its assets in place' do
      g = position(144)
      nsb = g.corporation_by_id('NSB')
      expect(nsb).to be_receivership
      expect(nsb.presidents_share.owner).to eq(g.share_pool)
      expect(g.operating_order).not_to include(nsb)
      expect(nsb.tokens.first.hex.id).to eq('D7')
      expect(g.buyable_bank_owned_companies.map(&:id)).to eq(['3'])
    end

    it 'merges the minors into SJ and delays operation until the next round' do
      before = position(267)
      expect(before.sj).not_to be_floated
      expect(before.sj.shares.count { |share| !share.buyable }).to eq(3)
      after = position(268)
      expect(after.minors).to all(be_closed)
      expect(after.sj).to be_floated
      expect(after.sj.cash).to eq(700 + before.minors.sum(&:cash))
      expect(after.sj).to be_assigned('Ferry')
      expect(after.sj.shares).to be_empty
      expect(after.round.entities).not_to include(after.sj)
      expect(after.operating_order).to include(after.sj)
      expect(after.spenders.sum(&:cash)).to eq(6000)
    end

    it 'returns a duplicate ferry token to the pool on merger' do
      g = position(267)
      g.minor_by_id('1').assign!('Ferry')
      g.corporation_by_id('VR').remove_assignment!('Ferry')
      g.event_close_companies!
      g.event_close_minors!
      expect(g.sj).to be_assigned('Ferry')
      expect(g.bonus_token_available?('Ferry')).to be(true)
    end

    it 'protects the NSB home and the extra destination station through the Oslo upgrade' do
      minor = game.minor_by_id('3')
      game.after_buy_company(game.players.first, game.company_by_id('3'), 200)
      oslo = game.destination(minor)
      oslo.lay(game.tiles.find { |tile| tile.name == '5' })
      expect(game.destination_token_available?(minor)).to be(true)
      game.place_destination_token!(minor)
      green = game.tiles.find { |tile| tile.name == '622' }
      expect(game.upgrades_to?(oslo.tile, green)).to be(true)
      oslo.lay(green)
      city = green.cities.first
      expect(city).to be_reserved_by(game.corporation_by_id('NSB'))
      expect(city.tokens).to eq([nil, minor.tokens.last])
      expect(game.upgrades_to?(green, game.tiles.find { |tile| tile.name == '582' })).to be(false)
      expect(game.upgrades_to?(green, game.tiles.find { |tile| tile.name == '623' })).to be(true)
    end

    it 'does not displace a station from a full green destination' do
      minor = game.minor_by_id('1')
      game.destination(minor).lay(game.tiles.find { |tile| tile.name == '15' })
      city = game.destination(minor).tile.cities.first
      game.corporations.take(2).each { |corp| city.place_token(corp, corp.next_token, free: true) }
      expect(game.destination_token_available?(minor)).to be(false)
    end

    it 'keeps the chosen train type on resale and prohibits a second bank train of that type' do
      g = position(36)
      minor = g.current_entity
      train = g.depot.depot_trains.first
      g.process_action(Action::BuyTrain.new(minor, train: train, price: 80, variant: '1+1')).maybe_raise!
      expect(train.variants.keys).to eq(['1+1'])
      expect(g.current_entity).not_to eq(minor)
      expect(minor.cash).to eq(140)
    end

    it 'allows a new train of the same type after buying from the pool' do
      g = position(36)
      minor = g.current_entity
      discarded = g.depot.depot_trains.first
      g.depot.reclaim_train(discarded)
      fresh = g.depot.upcoming.first
      g.process_action(Action::BuyTrain.new(minor, train: discarded, price: 100)).maybe_raise!
      expect(g.current_entity).to eq(minor)
      g.process_action(Action::BuyTrain.new(minor, train: fresh, price: 100)).maybe_raise!
      expect(minor.trains).to eq([discarded, fresh])
    end

    it 'charges the face value for a train from the bank' do
      g = position(36)
      action = Action::BuyTrain.new(g.current_entity, train: g.depot.depot_trains.first, price: 1)
      expect { g.process_action(action).maybe_raise! }.to raise_error(GameError, /face value/)
    end

    it 'allows towns in unused city slots on plus trains' do
      train = game.train_by_id('3-0')
      train.variant = '2+2'
      route = Route.new(game, game.phase, train)
      city = game.hex_by_id('G4').tile.cities.first
      towns = %w[D5 E10 F7].map { |id| game.hex_by_id(id).tile.towns.first }
      expect { game.check_distance(route, [city, *towns]) }.not_to raise_error
      expect { game.check_distance(route, [city, city, city]) }.to raise_error(GameError)
    end

    it 'requires a token at the only off-map endpoint' do
      corp = game.corporations.first
      train = game.trains.first
      game.buy_train(corp, train, :free)
      route = Route.new(game, game.phase, train)
      city = game.hex_by_id('G4').tile.cities.first
      red = game.hex_by_id('G2').tile.cities.first
      expect { game.check_distance(route, [city, red]) }.to raise_error(GameError, /station/)
      red.place_token(corp, corp.next_token, free: true)
      expect { game.check_distance(route, [city, red]) }.not_to raise_error
      expect do
        game.check_distance(route, [game.hex_by_id('F1').tile.cities.first, red])
      end.to raise_error(GameError, /one off-map/)
    end

    it 'doubles the ferry on a 4D and excludes Kiruna from express bonuses' do
      corp = game.corporations.first
      corp.assign!('Mine')
      corp.assign!('Ferry')
      train = game.train_by_id('4D-0')
      game.buy_train(corp, train, :free)
      route = Route.new(game, game.phase, train)
      allow(route).to receive(:all_hexes).and_return([game.hex_by_id('G12')])
      allow(route).to receive(:hexes).and_return([game.hex_by_id('A20')])
      expect(game.revenue_for(route, [])).to eq(40)
    end
  end
end
