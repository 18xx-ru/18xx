# frozen_string_literal: true

require_relative '../../../../lib/engine'

describe Engine::Part::EdgeStop do
  let(:west) { Engine::Hex.new('A1', layout: :flat) }
  let(:east) { Engine::Hex.new('F8', layout: :flat) }

  it 'connects the designated edges in both directions and leaves adjacent edges alone' do
    stop = described_class.new('pass', [[west, 2], [east, 1]], '20')
    expect(west.neighbors.fetch(2)).to equal(east)
    expect(east.neighbors.fetch(1)).to equal(west)
    expect(west.invert(2)).to eq(1)
    expect(east.invert(1)).to eq(2)
    expect(west.invert(3)).to eq(0)
    expect(west.edge_links.fetch(2)).to equal(stop)
    expect(east.edge_links.fetch(1)).to equal(stop)
  end

  it 'allows a two-stop train to use a plain connection alongside an edge stop' do
    west.tile = Engine::Tile.for('6')
    east.tile = Engine::Tile.for('5')
    stop = described_class.new('pass', [[west, 0], [east, 0]], '20')
    west.connect_edge(2, east, 1)
    east.connect_edge(1, west, 2)

    game = Engine.game_by_title('1889').new(%w[A B])
    allow(game).to receive(:edge_stops).and_return('pass' => stop)
    train = game.trains.find { |t| t.distance == 2 }
    train.owner = game.corporations.first
    left, right = [west, east].map { |hex| hex.tile.cities.first }
    left.place_token(train.owner, train.owner.tokens.first, free: true, check_tokenable: false)

    route = Engine::Route.new(game, game.phase, train)
    route.touch_node(left)
    route.touch_node(right)
    expect(route.paths).to contain_exactly(west.paths[2].first, east.paths[1].first)
    expect(route.visited_stops).to contain_exactly(left, right)
    expect(route.revenue).to eq(40)
  end

  it 'rejects an occupied end without connecting the other end' do
    east.all_neighbors[1] = west
    expect { described_class.new('pass', [[west, 2], [east, 1]], '20') }.to raise_error(Engine::GameError)
    expect(west.neighbors).to be_empty
  end
end
