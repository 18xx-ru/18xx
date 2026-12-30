# frozen_string_literal: true

require 'spec_helper'
require 'view/game/route_selector'

describe View::Game::RouteSelector do
  let(:game) { Engine::Game::G1889::Game.new(%w[a b c]) }
  let(:router) { Engine::AutoRouter.new(game) }
  let(:component) do
    described_class.new(nil, game: game, autorouter: router, autorouter_running: true, routes: [double('route')])
  end

  it 'stops a running auto-router and clears it from the store on cleanup' do
    router.running = true

    component.cleanup

    expect(router.running).to be(false)
    expect(component.store).to include(autorouter: nil, autorouter_running: false, routes: [], selected_route: nil)
  end

  describe 'buttons' do
    let(:game) { Engine::Game.load(JSON.parse(File.read('public/fixtures/1889/962.json')), at_action: 374) }
    let(:running) { true }
    let(:game_data) { { 'mode' => :hotseat } }
    let(:component) do
      described_class.new(nil, game: game, game_data: game_data, autorouter: running ? router : nil,
                               autorouter_running: running, routes: [], selected_route: nil)
    end

    before do
      router.running = running
      %i[adjustable_train_list? adjustable_train_sizes?].each do |name|
        game.define_singleton_method(name) { |_entity| false }
      end
      game.define_singleton_method(:reset_adjustable_trains!) { |_entity, _routes| nil }
      allow(component).to receive(:h) { |tag, props = {}, children = nil| [tag, props, children] }
      allow(component).to receive(:update)
      allow(component).to receive(:setting_for).and_return(nil)
    end

    it 'keeps draft routes across renders until a new tile is laid' do
      allow(component).to receive(:route_prop).and_return('#A40122')
      lays = []
      allow(game.round).to receive(:laid_hexes).and_return(lays)
      component.render
      route = component.store[:selected_route]
      expect(route).not_to be_nil

      component.render
      expect(component.store[:selected_route]).to equal(route)
      lays << game.hexes.first
      component.render
      expect(component.store[:selected_route]).not_to equal(route)
    end

    context 'when a company upgrades a stop during Run Routes' do
      let(:game) { Engine::Game::G22Mars::Game.new(%w[A B C D], seed: 105_100) }

      it 'keeps the draft on selection and discards it when the tile is replaced' do
        allow(component).to receive(:route_prop).and_return('#A40122')
        corp = game.corporation_by_id('TRE')
        game.par_corporation(corp, game.stock_market.par_prices.first)
        game.share_pool.buy_shares(game.players.first, corp.presidents_share)
        game.place_home_token(corp)
        game.buy_train(corp, game.depot.upcoming.first, :free)
        park = game.company_by_id('AAP')
        game.assign_card!(park, corp)
        hex = game.hex_by_id('D7')
        hex.lay(game.tile_by_id('4-0'))
        home = game.hex_by_id('D9')
        home.lay(game.tile_by_id('M3-0'))
        steps = Engine::Game::G22Mars::Step
        round = Engine::Round::Operating.new(game, [steps::AmusementPark, steps::SpecialChoose, steps::Route])
        game.instance_variable_set(:@round, round)
        round.setup

        component.render
        route = component.store[:selected_route]
        route.touch_node(home.tile.cities.first)
        route.touch_node(hex.tile.towns.first)
        expect(route.revenue).to eq(30)

        component.store(:selected_company, park, skip: true)
        component.render
        expect(component.store[:selected_route]).to equal(route)

        round.process_action(Engine::Action::LayTile.new(park, tile: game.tile_by_id('AAP-0'), hex: hex, rotation: 0))
        component.render
        expect(component.active_routes).to be_empty
        expect(component.store[:selected_route].last_node).to be_nil
      end
    end

    def buttons
      found = {}
      collect = lambda do |node|
        next unless node.is_a?(Array)

        if node[0].to_s.start_with?('button') && node[2].is_a?(String)
          found[node[2]] = node[1][:on][:click]
        else
          node.each { |child| collect.call(child) }
        end
      end
      collect.call(component.actions(false))
      found
    end

    ['Clear Train', 'Clear All', 'Reset', 'Stop Auto'].each do |label|
      it "stops a running auto-router when #{label} is clicked" do
        buttons.fetch(label).call

        expect(router.running).to be(false)
        expect(component.store).to include(autorouter: nil, autorouter_running: false)
      end
    end

    describe 'Auto hint' do
      let(:running) { false }
      let(:hint) { 'Auto skips existing routes. Clear All first to reroute.' }

      before { allow(component).to receive(:route_prop).and_return('#000000') }

      it 'is shown when Auto is offered' do
        expect(component.render.flatten).to include(hint)
      end

      context 'when Auto is not offered' do
        let(:game_data) { { 'mode' => :multi } }

        it 'is not shown' do
          expect(component.render.flatten).not_to include(hint)
        end
      end
    end

    context 'when Auto has been clicked' do
      let(:running) { false }
      let(:found_routes) { [double('route', paths: [])] }

      def click_auto
        callback = nil
        allow_any_instance_of(Engine::AutoRouter).to receive(:compute) { |_router, _corp, **opts| callback = opts[:callback] }
        buttons.fetch('Auto').call
        callback
      end

      it 'shows the routes the auto-router calls back with' do
        click_auto.call(found_routes)

        expect(component.store[:routes]).to equal(found_routes)
      end

      it 'ignores the auto-router once a train is cleared' do
        callback = click_auto
        buttons.fetch('Clear Train').call

        callback.call(found_routes)

        expect(component.store[:routes]).to eq([])
        expect(component.store[:autorouter]).to be_nil
      end
    end
  end
end
