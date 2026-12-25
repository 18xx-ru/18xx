# frozen_string_literal: true

module Engine
  module Game
    module G22Mars
      module Entities
        # Keep permits in rulebook order (§13) so each seed reproduces the same deal.
        COMPANIES = [
          {
            name: 'VIP Evacuation Plan',
            sym: 'VEP',
            type: :revolt,
            value: 0,
            desc: 'Use once to increase the value of every tourist colony token (T) on the board by +10c.'\
                  ' This increase applies to all trains stopping at T colonies.',
            color: :red,
            text_color: :white,
          },
          {
            name: 'Stopped Riot',
            sym: 'SR',
            type: :revolt,
            value: 0,
            desc: 'After revolt, pay 20c at the start of an operating turn to remove one revolt token '\
                  'or turn it back into a convict token.',
            color: :red,
            text_color: :white,
          },
          {
            name: 'Tourist Evacuation',
            sym: 'TE',
            type: :revolt,
            value: 0,
            desc: 'After revolt, pay 20c at the start of an operating turn to remove up to three tourist tokens.',
            color: :red,
            text_color: :white,
          },
          {
            name: 'Security Forces Operation',
            sym: 'SFO',
            type: :revolt,
            value: 0,
            desc: 'After revolt, pay 20c at the start of an operating turn to remove all revolt tokens in one cluster.',
            color: :red,
            text_color: :white,
          },
          {
            name: 'Mining Area Alpha',
            sym: 'MAA',
            type: :mining,
            value: 15,
            revenue: 5,
            desc: 'Assign to a corporation to give it exclusive rights to build track and run trains'\
                  ' through the Mining Area Alpha.  This permit stops generating revenue after the tile is laid'\
                  ' in Mining Area Alpha hex.',
            color: :brown,
            text_color: :white,
          },
          {
            name: 'Mining Area Gamma',
            sym: 'MAG',
            type: :mining,
            value: 15,
            revenue: 5,
            desc: 'Assign to a corporation to give it exclusive rights to build track and run trains'\
                  ' through the Mining Area Gamma.  This permit stops generating revenue after the tile is laid'\
                  ' in Mining Area Gamma hex.',
            color: :brown,
            text_color: :white,
          },
          {
            name: 'Android Amusement Park',
            sym: 'AAP',
            value: 25,
            revenue: 5,
            desc: 'Once assigned, the corporation can place the Android Amusement Park tile'\
                  ' in an outpost hex either as a new tile or as a replacement of a yellow tile.'\
                  ' This is a free action during the corporation’s operating turn.',
            abilities: [
              {
                type: 'tile_lay',
                owner_type: 'corporation',
                when: 'owning_corp_or_turn',
                free: true,
                tiles: ['AAP'],
                hexes: [],
                count: 1,
                closed_when_used_up: true,
              },
            ],
          },
          {
            name: 'Labor Transports',
            sym: 'LT',
            value: 15,
            revenue: 5,
            desc: 'Assign to a corporation. Activate when running trains to gain 10c per stop at the Robot Factory, '\
                  'Android Amusement Park or Paradise City. Income ends on first use. Discard at revolt.',
          },
          {
            name: 'Paradise City',
            sym: 'PC',
            value: 20,
            revenue: 5,
            desc: 'The owner can place a white "T" token in a colony hex that does not contain a M or C colony.'\
                  ' This extra income token does not claim a colony space and increases the income by +10c'\
                  ' for all trains stopping in either cluster of this hex.',
          },
          {
            name: 'Robot Factory',
            sym: 'RF',
            value: 20,
            revenue: 5,
            desc: 'The owner can place the white RF token in any hex with a M or C colony token on it.'\
                  ' This extra token can be placed under an existing colony token or in a free slot and'\
                  ' increases the income by +10c for all trains stopping in that cluster.'\
                  ' If placed in a free slot, it will block train passage according to normal colony rules.',
          },
          {
            name: 'Government Decision',
            sym: 'GD',
            value: 25,
            revenue: 5,
            desc: 'During colony placement, move a non-tourist token of a corporation in which the CEO holds shares. '\
                  'Ignore route access but observe all colony restrictions.',
          },
          {
            name: 'Infrastructure Push',
            sym: 'IP',
            value: 25,
            revenue: 5,
            desc: 'Once assigned, use the normal track action to upgrade a tile one color ahead of the phase, up to gray.',
          },
          {
            name: 'Train Availability',
            sym: 'TA',
            value: 20,
            revenue: 5,
            desc: 'Remove a 2, 3, 4 or 5 train from the depot.',
          },
          {
            name: 'Prototype Hyperdrive',
            sym: 'PH',
            value: 20,
            revenue: 5,
            desc: 'Assign to a corporation and extend one of its trains by a free outpost stop during each run.'\
                  ' If only colonies are passed along the route, no free stop can be made.'\
                  ' The permit is removed if the train rusts.',
          },
        ].freeze

        CORPORATIONS = [
          {
            sym: 'TRE',
            name: 'The Redline Express',
            logo: '22Mars/TRE',
            coordinates: 'D9',
            color: '#FB0007',
            text_color: 'white',
            tokens: [0, 0, 0, 0],
            shares: [20, 20, 20, 20, 20],
            float_percent: 20,
            max_ownership_percent: 100,
            always_market_price: true,
          },
          {
            sym: 'SMC',
            name: 'Space Minerals Corporation',
            logo: '22Mars/SMC',
            coordinates: 'C14',
            color: '#0B5453',
            text_color: 'white',
            tokens: [0, 0, 0, 0],
            shares: [20, 20, 20, 20, 20],
            float_percent: 20,
            max_ownership_percent: 100,
            always_market_price: true,
          },
          {
            sym: 'NWC',
            name: 'The New World Corporation',
            logo: '22Mars/NWC',
            coordinates: 'D11',
            color: '#A4ABB2',
            text_color: 'black',
            tokens: [0, 0, 0, 0],
            shares: [20, 20, 20, 20, 20],
            float_percent: 20,
            max_ownership_percent: 100,
            always_market_price: true,
          },
          {
            sym: 'PL',
            name: 'The Paradise Line',
            logo: '22Mars/PL',
            coordinates: 'G14',
            color: '#BF5206',
            text_color: 'black',
            tokens: [0, 0, 0, 0],
            shares: [20, 20, 20, 20, 20],
            float_percent: 20,
            max_ownership_percent: 100,
            always_market_price: true,
          },
          {
            sym: 'MS',
            name: 'The Mars Shuttle',
            logo: '22Mars/MS',
            coordinates: 'I14',
            color: '#18C0FF',
            text_color: 'black',
            tokens: [0, 0, 0, 0],
            shares: [20, 20, 20, 20, 20],
            float_percent: 20,
            max_ownership_percent: 100,
            always_market_price: true,
          },
          {
            sym: 'SRC',
            name: 'The Star Rail Corporation',
            logo: '22Mars/SRC',
            coordinates: 'H7',
            city: 0,
            color: 'black',
            text_color: 'white',
            tokens: [0, 0, 0, 0],
            shares: [20, 20, 20, 20, 20],
            float_percent: 20,
            max_ownership_percent: 100,
            always_market_price: true,
          },
          {
            sym: 'IG',
            name: 'Intergalactic',
            logo: '22Mars/IG',
            coordinates: 'C6',
            city: 0,
            color: '#6B006D',
            text_color: 'white',
            tokens: [0, 0, 0, 0],
            shares: [20, 20, 20, 20, 20],
            float_percent: 20,
            max_ownership_percent: 100,
            always_market_price: true,
          },
          {
            sym: 'REX',
            name: 'The Robot Express',
            logo: '22Mars/REX',
            coordinates: 'H7',
            city: 1,
            color: '#FFFF0B',
            text_color: 'black',
            tokens: [0, 0, 0, 0],
            shares: [20, 20, 20, 20, 20],
            float_percent: 20,
            max_ownership_percent: 100,
            always_market_price: true,
          },
        ].freeze
      end
    end
  end
end
