# frozen_string_literal: true

require 'spec_helper'
require 'view/game/hex'
require 'view/game/titles/g_22_mars/outposts'

describe View::Game::G22Mars::Outposts do
  let(:game) { Engine::Game::G22Mars::Game.new(%w[A B C D], seed: 1) }
  let(:town) { game.edge_stops.fetch('outpost-B') }
  let(:route) do
    Engine::Route.new(game, game.phase, game.trains.first).tap do |route|
      allow(route).to receive_messages(paths: town.paths, corporation: game.corporations.first, visited_stops: [town])
    end
  end
  let(:component) { described_class.new(nil, game: game, routes: [route], start_pos: [1, 1]) }

  it 'aligns the lettered outposts in two matching rows' do
    map = described_class.new(nil, game: game, routes: [], start_pos: [1, 1])
    allow(map).to receive(:h) { |tag, props = {}, children = nil| [tag, props, children] }
    rows = Hash.new { |hash, y| hash[y] = {} }
    map.render.last.each do |_, props, shapes|
      next unless props[:on]

      label = shapes.last.last
      next if label.to_i.positive?

      x, y = props[:attrs][:transform].scan(/-?[\d.]+/).map(&:to_f)
      circle = shapes[-2][1][:attrs]
      rows[(y + circle[:cy]).round(1)][label] = x + circle[:cx]
    end
    expect(rows.size).to eq(2)
    expect(rows.values.first.keys).to match_array(('A'..'J').to_a)
    expect(rows.values.first).to eq(rows.values.last)
  end

  let(:tracks) { [] }
  let(:labels) { [] }

  before do
    allow(component).to receive(:route_prop).with(0, :color).and_return('blue')
    allow(component).to receive(:h) do |tag, props = {}, children = nil|
      labels << children if tag == :text
      if tag == described_class::HalfTrack
        track = tag.new(nil, **props)
        allow(track).to receive(:route_prop) { |_, key| { color: 'blue', width: 9, dash: '0' }.fetch(key) }
        allow(track).to receive(:h) do |_, part|
          tracks << part if part[:pass] == 1
          part
        end
        track.render
      else
        [tag, props, children]
      end
    end
  end

  it 'draws each outpost path at one end and pays a through route once' do
    component.render
    expect(tracks.map { |part| part[:path] }).to match_array(game.edge_stops.values.flat_map(&:paths))
    expect(tracks.select { |part| part[:color] == 'blue' }.map { |part| part[:path] }).to match_array(town.paths)
    expect(labels.count('B')).to eq(2)
    expect(labels.count('+10')).to eq(1)
  end

  it 'highlights only the used end and shows its doubled value on an 8 train' do
    train = game.trains.find { |t| t.name == '8' }
    allow(route).to receive_messages(paths: [town.paths.first], train: train, visited_stops: [game.cities.first, town])

    component.render
    expect(tracks.select { |part| part[:color] == 'blue' }.map { |part| part[:path] }).to eq([town.paths.first])
    expect(labels.grep(/^\+/)).to eq(['+20'])
  end
end
