# frozen_string_literal: true

require 'spec_helper'
require 'view/game/hex'
require 'view/game/titles/g_22_mars/outposts'

describe View::Game::G22Mars::Outposts do
  let(:game) { Engine::Game::G22Mars::Game.new(%w[A B C D], seed: 1) }
  let(:town) { game.edge_stops.fetch('outpost-B') }
  let(:route) { instance_double(Engine::Route, paths: town.paths, paths_for: town.paths) }
  let(:component) { described_class.new(nil, game: game, routes: [route], start_pos: [1, 1]) }

  it 'draws each outpost path at one end and pays a through route once' do
    tracks = []
    labels = []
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

    component.render
    expect(tracks.map { |part| part[:path] }).to match_array(game.edge_stops.values.flat_map(&:paths))
    expect(tracks.select { |part| part[:color] == 'blue' }.map { |part| part[:path] }).to match_array(town.paths)
    expect(labels.count('B')).to eq(2)
    expect(labels.count('+10')).to eq(1)
  end
end
