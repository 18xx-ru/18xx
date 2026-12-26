# frozen_string_literal: true

require 'spec_helper'
require 'view/game/hex'
require 'view/game/titles/g_22_mars/alternative_region'

describe View::Game::G22Mars::AlternativeRegion do
  let(:game) { Engine::Game::G22Mars::Game.new(%w[A B], seed: 1, optional_rules: rules) }
  let(:stop) { game.hex_by_id('H13').tile.nodes.first }
  let(:paths) { entries.map { |id| game.hex_by_id(id).tile.paths.first } }
  let(:route) { instance_double(Engine::Route, paths: paths) }
  let(:component) { described_class.new(nil, game: game, routes: [route], start_pos: [1, 1]) }
  let(:region) { component.render }
  let(:parts) { Hash.new { |hash, tag| hash[tag] = [] } }

  before do
    allow(component).to receive(:route_prop).with(0, :color).and_return('blue')
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      parts[tag] << props
      [tag, props, children]
    end
  end

  context 'with Olympus Mons' do
    let(:rules) { [:olympus_mons] }
    let(:entries) { %w[I12] }

    it 'highlights only the used entrance and selects a single terminal stop' do
      region
      expect(parts[View::Game::Part::LocationName].first[:tile]).to eq(stop.tile)
      expect(parts[View::Game::Part::SingleRevenue].first).to include(revenue: 0, force: true)
      arrows = parts[View::Game::Part::TrackOffboard]
      expect(arrows.size).to eq(18)
      expect(arrows.select { |arrow| arrow[:color] == 'blue' }.map { |arrow| arrow[:path] }).to eq(paths)
      expect(component).to receive(:touch_node).with(stop)
      region[1][:on][:click].call
    end
  end

  context 'with Red Desert' do
    let(:rules) { [] }
    let(:entries) { %w[I12 G14] }

    it 'draws both legs of a through route to a single town' do
      region
      expect(parts[View::Game::Part::SingleRevenue].first).to include(revenue: 10)
      expect(parts[:path].count { |line| line[:attrs][:stroke] == 'blue' }).to eq(2)
      expect(component).to receive(:touch_node).with(stop)
      region[1][:on][:click].call
    end
  end
end
