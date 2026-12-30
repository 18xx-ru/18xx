# frozen_string_literal: true

require_relative '../../company'

module Engine
  module Game
    module G22Mars
      class Company < Engine::Company
        def initialize(abilities: [], **)
          super(abilities: [*abilities, { type: 'choose_ability', when: 'any' }], **)
        end

        def revolt?
          type == :revolt
        end

        def mining?
          type == :mining
        end

        def activated?
          !revolt? && revenue.zero?
        end
      end
    end
  end
end
