# frozen_string_literal: true

require_relative '../meta'

module Engine
  module Game
    module G22Mars
      module Meta
        include Game::Meta

        DEV_STAGE = :prealpha

        GAME_DESIGNER = 'Jonas Jones'
        GAME_LOCATION = 'Mars'
        GAME_RULES_URL = 'https://docs.google.com/document/d/1o731hF2ZQk5jso4ntnRVvDZCck2Cb6U-VGVc1Tfdpos/edit'
        GAME_INFO_URL = 'https://github.com/tobymao/18xx/wiki/22Mars'

        PLAYER_RANGE = [2, 4].freeze

        OPTIONAL_RULES = [
          {
            sym: :three_regions,
            short_name: 'Three regions',
            desc: 'Use six corporations and the reduced train pool, as in the two-player game.',
            players: [3],
          },
          {
            sym: :olympus_mons,
            short_name: 'Olympus Mons',
            desc: 'Play with three regions and impassable Olympus Mons in place of the Red Desert outpost.',
            players: [2, 3],
          },
        ].freeze
      end
    end
  end
end
