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

  it 'rejects an occupied end without connecting the other end' do
    east.all_neighbors[1] = west
    expect { described_class.new('pass', [[west, 2], [east, 1]], '20') }.to raise_error(Engine::GameError)
    expect(west.neighbors).to be_empty
  end
end
