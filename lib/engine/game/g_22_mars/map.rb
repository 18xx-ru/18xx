# frozen_string_literal: true

require_relative '../edge_connections'

module Engine
  module Game
    module G22Mars
      module Map
        include EdgeConnections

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
        }.freeze

        EDGE_CONNECTIONS = {
          'Z1' => { edges: { 'C6' => 3, 'C14' => 0 }, town: { name: 'outpost-A', revenue: 10 } },
          'Z2' => { edges: { 'D5' => 2, 'D15' => 1 }, town: { name: 'outpost-B', revenue: 10 } },
          'Z3' => { edges: { 'D5' => 3, 'D15' => 0 }, town: { name: 'outpost-C', revenue: 10 } },
          'Z4' => { edges: { 'D5' => 4, 'D15' => 5 }, town: { name: 'outpost-D', revenue: 10 } },
          'Z5' => { edges: { 'E6' => 3, 'E14' => 0 }, town: { name: 'outpost-E', revenue: 10 } },
          'Z6' => { edges: { 'G6' => 3, 'G14' => 0 }, town: { name: 'outpost-F', revenue: 10 } },
          'Z7' => { edges: { 'H5' => 2, 'H15' => 1 }, town: { name: 'outpost-G', revenue: 10 } },
          'Z8' => { edges: { 'H5' => 3, 'H15' => 0 }, town: { name: 'outpost-H', revenue: 10 } },
          'Z9' => { edges: { 'H5' => 4, 'H15' => 5 }, town: { name: 'outpost-I', revenue: 10 } },
          'Z10' => { edges: { 'I6' => 3, 'I14' => 0 }, town: { name: 'outpost-J', revenue: 10 } },
          'Z11' => { edges: { 'C8' => 1, 'I8' => 5 }, town: { name: 'outpost-4', revenue: 10 } },
          'Z12' => { edges: { 'C8' => 2, 'I8' => 4 }, town: { name: 'outpost-3', revenue: 10 } },
          'Z13' => { edges: { 'C6' => 1, 'I6' => 5 }, town: { name: 'outpost-2', revenue: 10 } },
          'Z14' => { edges: { 'C6' => 2, 'I6' => 4 }, town: { name: 'outpost-1', revenue: 10 } },
          'Z15' => { edges: { 'C14' => 1, 'I14' => 5 }, town: { name: 'outpost-8', revenue: 10 } },
          'Z16' => { edges: { 'C14' => 2, 'I14' => 4 }, town: { name: 'outpost-7', revenue: 10 } },
          'Z17' => { edges: { 'C12' => 1, 'I12' => 5 }, town: { name: 'outpost-6', revenue: 10 } },
          'Z18' => { edges: { 'C12' => 2, 'I12' => 4 }, town: { name: 'outpost-5', revenue: 10 } },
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
