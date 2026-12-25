# frozen_string_literal: true

require 'spec_helper'
require 'sequel'

Sequel.mock
require_relative '../../models/game'

describe Game, '#actions_h' do
  let(:game) { described_class.new }
  let(:history) { [] }

  before do
    allow(game).to receive(:players).and_return([])
    allow(game).to receive(:user_id).and_return(1)
    allow(game).to receive(:actions).and_return(history)
  end

  def append(action)
    row = action.merge('id' => history.size + 1)
    history << double('Action', action: row)
    allow(history.last).to receive(:to_h) { row.dup }
  end

  def bids(**opts)
    game.actions_h(include_actions: true, **opts).filter_map { |action| action['bids'] }
  end

  it 'reveals only the bids in the closing action, even after undo' do
    append('type' => 'blind_bid', 'sealed' => true, 'bids' => [15])
    append('type' => 'undo')
    append('type' => 'blind_bid', 'sealed' => true, 'bids' => [10])
    expect(bids(logged_in_user_id: 1)).to eq([[0], [0]])
    expect(bids).to eq([[0], [0]])

    append('type' => 'blind_bid', 'sealed' => true, 'bids' => [5], 'reveals' => [3, 4], 'pending_reveal' => true)
    expect(bids).to eq([[0], [0]])
    expect(bids(include_pending: true)).to eq([[0], [10], [5]])
    history.last.action.delete('pending_reveal')
    expect(bids).to eq([[0], [10], [5]])
  end

  it 'leaves existing blind auctions unchanged' do
    append('type' => 'blind_bid', 'bids' => [1, 2])
    expect(bids).to eq([[1, 2]])
  end
end
