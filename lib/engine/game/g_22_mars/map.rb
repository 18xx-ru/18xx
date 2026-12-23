# frozen_string_literal: true

require_relative '../virtual_hexes'

module Engine
  module Game
    module G22Mars
      module Map
        include VirtualHexes

        TILES = {
          '3' => 2,
          '4' => 2,
          '7' => 2,
          '8' => 2,
          '9' => 2,
          '58' => 2,
          '19' => 1,
          '20' => 1,
          '23' => 1,
          '24' => 1,
          '25' => 1,
          '26' => 1,
          '27' => 1,
          '28' => 1,
          '29' => 1,
          '624' => 1,
          '39' => 1,
          '40' => 1,
          '41' => 1,
          '42' => 1,
          '44' => 1,
          '47' => 1,
          'M1' => {
            'count' => 2,
            'color' => 'yellow',
            'code' => 'city=revenue:10;path=a:0,b:_0;path=a:1,b:_0',
          },
          'M2' => {
            'count' => 3,
            'color' => 'yellow',
            'code' => 'city=revenue:10;path=a:0,b:_0;path=a:2,b:_0',
          },
          'M3' => {
            'count' => 3,
            'color' => 'yellow',
            'code' => 'city=revenue:10;path=a:0,b:_0;path=a:3,b:_0',
          },
          'M4' => {
            'count' => 3,
            'color' => 'green',
            'code' => 'city=revenue:20,slots:2;path=a:0,b:_0;path=a:3,b:_0;path=a:4,b:_0',
          },
          'M5' => {
            'count' => 2,
            'color' => 'green',
            'code' => 'city=revenue:20,slots:2;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0',
          },
          'M6' => {
            'count' => 3,
            'color' => 'green',
            'code' => 'city=revenue:20,slots:2;path=a:0,b:_0;path=a:2,b:_0;path=a:3,b:_0',
          },
          'M7' => {
            'count' => 2,
            'color' => 'green',
            'code' => 'city=revenue:20,slots:2;path=a:0,b:_0;path=a:2,b:_0;path=a:4,b:_0',
          },
          'M8' => {
            'count' => 1,
            'color' => 'brown',
            'code' => 'city=revenue:30,slots:2;path=a:0,b:_0;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0',
          },
          'M9' => {
            'count' => 2,
            'color' => 'brown',
            'code' => 'city=revenue:30,slots:3;path=a:0,b:_0;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0',
          },
          'M10' => {
            'count' => 1,
            'color' => 'brown',
            'code' => 'city=revenue:30,slots:2;path=a:0,b:_0;path=a:1,b:_0;path=a:2,b:_0;path=a:3,b:_0',
          },
          'M11' => {
            'count' => 1,
            'color' => 'brown',
            'code' => 'city=revenue:30,slots:3;path=a:0,b:_0;path=a:1,b:_0;path=a:2,b:_0;path=a:3,b:_0',
          },
          'M12' => {
            'count' => 1,
            'color' => 'brown',
            'code' => 'city=revenue:30,slots:2;path=a:0,b:_0;path=a:1,b:_0;path=a:3,b:_0;path=a:4,b:_0',
          },
          'M13' => {
            'count' => 1,
            'color' => 'brown',
            'code' => 'city=revenue:30,slots:3;path=a:0,b:_0;path=a:1,b:_0;path=a:3,b:_0;path=a:4,b:_0',
          },
          'M14' => {
            'count' => 2,
            'color' => 'gray',
            'code' => 'city=revenue:40,slots:3;path=a:0,b:_0;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0;path=a:5,b:_0',
          },
          'M15' => {
            'count' => 1,
            'color' => 'gray',
            'code' => 'city=revenue:40,slots:3;'\
                      'path=a:0,b:_0;path=a:1,b:_0;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0;path=a:5,b:_0',
          },
          'M16' => {
            'count' => 1,
            'color' => 'gray',
            'code' => 'city=revenue:40,slots:2;path=a:0,b:_0;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0;path=a:5,b:_0',
          },
          'CC1' => {
            'count' => 2,
            'color' => 'yellow',
            'code' => 'label=CC;city=revenue:20;city=revenue:20;path=a:0,b:_0;path=a:4,b:_1',
          },
          'CC2' => {
            'count' => 1,
            'color' => 'yellow',
            'code' => 'label=CC;city=revenue:20,loc:0;city=revenue:20,loc:3;path=a:5,b:_0;path=a:4,b:_1',
          },
          'CC3' => {
            'count' => 2,
            'color' => 'yellow',
            'code' => 'label=CC;city=revenue:20;city=revenue:20;path=a:0,b:_0;path=a:3,b:_1',
          },
          'CC4' => {
            'count' => 1,
            'color' => 'green',
            'code' => 'label=CC;city=revenue:30,loc:0;city=revenue:30,slots:2,loc:2;'\
                      'path=a:0,b:_0;path=a:4,b:_0;path=a:1,b:_1;path=a:3,b:_1',
          },
          'CC5' => {
            'count' => 1,
            'color' => 'green',
            'code' => 'label=CC;city=revenue:30,loc:3.5;city=revenue:30,slots:2,loc:0;'\
                      'path=a:3,b:_0;path=a:4,b:_0;path=a:0,b:_1;path=a:5,b:_1',
          },
          'CC6' => {
            'count' => 1,
            'color' => 'green',
            'code' => 'label=CC;city=revenue:30;city=revenue:30,slots:2;'\
                      'path=a:1,b:_0;path=a:4,b:_0;path=a:0,b:_1;path=a:5,b:_1',
          },
          'CC7' => {
            'count' => 1,
            'color' => 'green',
            'code' => 'label=CC;city=revenue:30;city=revenue:30,slots:2;'\
                      'path=a:3,b:_0;path=a:5,b:_0;path=a:0,b:_1;path=a:4,b:_1',
          },
          'CC8' => {
            'count' => 1,
            'color' => 'green',
            'code' => 'label=CC;city=revenue:30,slots:2;city=revenue:30;'\
                      'path=a:3,b:_0;path=a:5,b:_0;path=a:0,b:_1;path=a:4,b:_1',
          },
          'CC9' => {
            'count' => 1,
            'color' => 'green',
            'code' => 'label=CC;city=revenue:30,slots:2;city=revenue:30;'\
                      'path=a:1,b:_0;path=a:4,b:_0;path=a:0,b:_1;path=a:5,b:_1',
          },
          'CC10' => {
            'count' => 1,
            'color' => 'green',
            'code' => 'label=CC;city=revenue:30,slots:2;city=revenue:30;path=a:0,b:_0;path=a:4,b:_0;path=a:1,b:_1;path=a:3,b:_1',
          },
          'CC11' => {
            'count' => 1,
            'color' => 'green',
            'code' => 'label=CC;city=revenue:30,slots:2;city=revenue:30;path=a:3,b:_0;path=a:4,b:_0;path=a:0,b:_1;path=a:5,b:_1',
          },
          'CC12' => {
            'count' => 2,
            'color' => 'brown',
            'code' => 'label=CC;city=revenue:40,slots:2,loc:0;city=revenue:40,slots:2,loc:3;'\
                      'path=a:0,b:_0;path=a:1,b:_0;path=a:2,b:_1;path=a:3,b:_1;path=a:4,b:_1;path=a:5,b:_0',
          },
          'CC13' => {
            'count' => 1,
            'color' => 'brown',
            'code' => 'label=CC;city=revenue:40,slots:2;city=revenue:40,slots:2;'\
                      'path=a:0,b:_0;path=a:4,b:_0;path=a:5,b:_0;path=a:3,b:_1;path=a:4,b:_1;path=a:5,b:_1',
          },
          'CC14' => {
            'count' => 1,
            'color' => 'brown',
            'code' => 'label=CC;city=revenue:40,slots:2,loc:0;city=revenue:40,slots:2,loc:3;'\
                      'path=a:0,b:_0;path=a:5,b:_0;path=a:1,b:4;path=a:2,b:_1;path=a:3,b:_1',
          },
          'CC15' => {
            'count' => 1,
            'color' => 'brown',
            'code' => 'label=CC;city=revenue:40,slots:2,loc:0;city=revenue:40,slots:2,loc:3;'\
                      'path=a:0,b:_0;path=a:5,b:_0;path=a:1,b:4;path=a:3,b:_1;path=a:4,b:_1',
          },
          'CC16' => {
            'count' => 1,
            'color' => 'gray',
            'code' => 'label=CC;city=revenue:50,slots:2,loc:0;city=revenue:50,slots:2,loc:3;'\
                      'path=a:0,b:_0;path=a:1,b:_0;path=a:2,b:_1;path=a:3,b:_1;path=a:4,b:_1;path=a:5,b:_0;path=a:_0,b:_1',
          },
          'CC17' => {
            'count' => 1,
            'color' => 'gray',
            'code' => 'label=CC;city=revenue:50,slots:2,loc:0;city=revenue:50,slots:2,loc:3;'\
                      'path=a:0,b:_0;path=a:5,b:_0;path=a:1,b:4;path=a:2,b:_1;path=a:3,b:_1',
          },
          'CC18' => {
            'count' => 1,
            'color' => 'gray',
            'code' => 'label=CC;city=revenue:50,slots:2,loc:0.5;city=revenue:50,slots:2;'\
                      'path=a:0,b:_0;path=a:1,b:_0;path=a:4,b:_0;path=a:5,b:_0;path=a:3,b:_1;path=a:4,b:_1;path=a:5,b:_1',
          },
          'AAP' => {
            'count' => 1,
            'color' => 'green',
            'code' => 'label=AAP;town=revenue:30;path=a:0,b:_0;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0',
          },
          'MB' => {
            'count' => 1,
            'color' => 'black',
            'code' => 'city=revenue:30,slots:3;'\
                      'path=a:0,b:_0;path=a:1,b:_0;path=a:2,b:_0;path=a:3,b:_0;path=a:4,b:_0;path=a:5,b:_0',
          },
        }.freeze

        REGIONS = [
          %w[D7 D9 C8 C6 D5 E6 E8],
          %w[D13 D15 C14 C12 D11 E12 E14],
          %w[H7 H9 G8 G6 H5 I6 I8],
          %w[H13 H15 G14 G12 H11 I12 I14],
        ].freeze

        MINES = { 'MAG' => 'D13', 'MAA' => 'H15' }.freeze

        LOCATION_NAMES = {
          'D13' => 'Mining Area Gamma',
          'H15' => 'Mining Area Alpha',
          'Z1' => 'outpost-A',
          'Z2' => 'outpost-B',
          'Z3' => 'outpost-C',
          'Z4' => 'outpost-D',
          'Z5' => 'outpost-E',
          'Z6' => 'outpost-F',
          'Z7' => 'outpost-G',
          'Z8' => 'outpost-H',
          'Z9' => 'outpost-I',
          'Z10' => 'outpost-J',
          'Z11' => 'outpost-4',
          'Z12' => 'outpost-3',
          'Z13' => 'outpost-2',
          'Z14' => 'outpost-1',
          'Z15' => 'outpost-8',
          'Z16' => 'outpost-7',
          'Z17' => 'outpost-6',
          'Z18' => 'outpost-5',
        }.freeze

        VIRTUAL_HEXES = {
          'Z1' => { tile: 'town=revenue:10;path=a:0,b:_0;path=a:3,b:_0', neighbors: { 0 => 'C6', 3 => 'C14' } },
          'Z2' => { tile: 'town=revenue:10;path=a:5,b:_0;path=a:4,b:_0', neighbors: { 5 => 'D5', 4 => 'D15' } },
          'Z3' => { tile: 'town=revenue:10;path=a:0,b:_0;path=a:3,b:_0', neighbors: { 0 => 'D5', 3 => 'D15' } },
          'Z4' => { tile: 'town=revenue:10;path=a:1,b:_0;path=a:2,b:_0', neighbors: { 1 => 'D5', 2 => 'D15' } },
          'Z5' => { tile: 'town=revenue:10;path=a:0,b:_0;path=a:3,b:_0', neighbors: { 0 => 'E6', 3 => 'E14' } },
          'Z6' => { tile: 'town=revenue:10;path=a:0,b:_0;path=a:3,b:_0', neighbors: { 0 => 'G6', 3 => 'G14' } },
          'Z7' => { tile: 'town=revenue:10;path=a:5,b:_0;path=a:4,b:_0', neighbors: { 5 => 'H5', 4 => 'H15' } },
          'Z8' => { tile: 'town=revenue:10;path=a:0,b:_0;path=a:3,b:_0', neighbors: { 0 => 'H5', 3 => 'H15' } },
          'Z9' => { tile: 'town=revenue:10;path=a:1,b:_0;path=a:2,b:_0', neighbors: { 1 => 'H5', 2 => 'H15' } },
          'Z10' => { tile: 'town=revenue:10;path=a:0,b:_0;path=a:3,b:_0', neighbors: { 0 => 'I6', 3 => 'I14' } },
          'Z11' => { tile: 'town=revenue:10;path=a:4,b:_0;path=a:2,b:_0', neighbors: { 4 => 'C8', 2 => 'I8' } },
          'Z12' => { tile: 'town=revenue:10;path=a:5,b:_0;path=a:1,b:_0', neighbors: { 5 => 'C8', 1 => 'I8' } },
          'Z13' => { tile: 'town=revenue:10;path=a:4,b:_0;path=a:2,b:_0', neighbors: { 4 => 'C6', 2 => 'I6' } },
          'Z14' => { tile: 'town=revenue:10;path=a:5,b:_0;path=a:1,b:_0', neighbors: { 5 => 'C6', 1 => 'I6' } },
          'Z15' => { tile: 'town=revenue:10;path=a:4,b:_0;path=a:2,b:_0', neighbors: { 4 => 'C14', 2 => 'I14' } },
          'Z16' => { tile: 'town=revenue:10;path=a:5,b:_0;path=a:1,b:_0', neighbors: { 5 => 'C14', 1 => 'I14' } },
          'Z17' => { tile: 'town=revenue:10;path=a:4,b:_0;path=a:2,b:_0', neighbors: { 4 => 'C12', 2 => 'I12' } },
          'Z18' => { tile: 'town=revenue:10;path=a:5,b:_0;path=a:1,b:_0', neighbors: { 5 => 'C12', 1 => 'I12' } },
        }.freeze

        HEXES = {
          white: {
            # Board 1
            ['C6'] => 'city=revenue:20;city=revenue:20;label=CC',
            ['C8'] => 'city=revenue:10',
            ['D5'] => '',
            ['D7'] => 'town',
            ['D9'] => 'city=revenue:10',
            ['E6'] => '',
            ['E8'] => 'city=revenue:20;city=revenue:20;label=CC',
            # Board 2
            ['C12'] => 'city=revenue:10',
            ['C14'] => 'city=revenue:10',
            ['D11'] => 'city=revenue:10',
            ['D13'] => 'frame=color:#00aa00',
            ['D15'] => 'town',
            ['E12'] => '',
            ['E14'] => 'city=revenue:10',
            # Board 3
            ['G6'] => '',
            ['G8'] => 'city=revenue:10',
            ['H5'] => 'city=revenue:20;city=revenue:20;label=CC',
            ['H7'] => 'city=revenue:20;city=revenue:20;label=CC',
            ['H9'] => 'town',
            ['I6'] => '',
            ['I8'] => 'city=revenue:10',
            # Board 4
            ['G12'] => '',
            ['G14'] => 'city=revenue:10',
            ['H11'] => 'city=revenue:20;city=revenue:20;label=CC',
            ['H13'] => 'city=revenue:10',
            ['H15'] => 'frame=color:#aa0000',
            ['I12'] => 'town',
            ['I14'] => 'city=revenue:10',
          },
          gray: {
            %w[C10 G10] => 'path=a:0,b:3;'\
                           'path=a:4,b:5',
            %w[E10 I10] => 'path=a:0,b:3;'\
                           'path=a:1,b:2',
            %w[F5 F11] => 'path=a:1,b:5',
            %w[F7 F13] => 'path=a:2,b:4;'\
                          'path=a:1,b:5',
            %w[F9 F15] => 'path=a:2,b:4',
          },
        }.freeze

        LAYOUT = :flat
      end
    end
  end
end
