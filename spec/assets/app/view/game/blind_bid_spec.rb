# frozen_string_literal: true

require 'spec_helper'
require 'view/game/blind_bid'

describe View::Game::BlindBid do
  it 'validates every bid before submitting the amounts in company order' do
    game = Engine::Game::G1841::Game.new(%w[A B C D], optional_rules: [:version_1])
    component = described_class.new(nil, game: game)
    fields = []
    submit = nil
    allow(component).to receive(:h) do |tag, props = {}, _children = nil|
      submit = props.dig(:on, :click) if tag == 'button'
      next unless tag == 'input.no_margin'

      expect(props[:attrs]).to include(required: true, min: 0, max: game.current_entity.cash)
      field = double('number input', reportValidity: true)
      allow(field).to receive(:[]).with('valueAsNumber').and_return(20 + fields.size)
      fields << field
      double(JS: { 'elm' => double(JS: field) })
    end

    component.render
    expect(fields.size).to eq(game.companies.size)
    allow(fields.last).to receive(:reportValidity).and_return(false, true)
    expect(component).to receive(:process_action).once do |action|
      expect(action.bids).to eq(fields.each_index.map { |i| 20 + i })
    end
    submit.call
    submit.call
  end
end
