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
  let(:labels) { region.last.select { |tag, _| tag == :text }.map(&:last) }
  let(:lines) { region.last.filter_map { |tag, props| props[:attrs] if tag == :path } }

  before do
    allow(component).to receive(:route_prop).with(0, :color).and_return('blue')
    allow(component).to receive(:h) { |tag, props = {}, children = nil| [tag, props, children] }
  end

  context 'with Olympus Mons' do
    let(:rules) { [:olympus_mons] }
    let(:entries) { %w[I12] }

    it 'highlights only the used entrance and selects a single terminal stop' do
      expect(labels).to eq(['Olympus Mons', '0c'])
      expect(lines.count { |line| line[:transform] }).to eq(18)
      expect(lines.count { |line| line[:fill] == 'blue' }).to eq(1)
      expect(lines.none? { |line| line[:stroke] == 'blue' }).to be(true)
      expect(component).to receive(:touch_node).with(stop)
      region[1][:on][:click].call
    end
  end

  context 'with Red Desert' do
    let(:rules) { [] }
    let(:entries) { %w[I12 G14] }

    it 'draws both legs of a through route to a single town' do
      expect(labels).to eq(['Red Desert', '10c'])
      expect(lines.count { |line| line[:stroke] == 'blue' }).to eq(2)
      expect(component).to receive(:touch_node).with(stop)
      region[1][:on][:click].call
    end
  end
end
