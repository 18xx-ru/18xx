# frozen_string_literal: true

require_relative 'meta'
require_relative '../base'
require_relative 'entities'
require_relative 'map'

module Engine
  module Game
    module G18Scan
      class Game < Game::Base
        include_meta(G18Scan::Meta)
        include Map
        include Entities

        DIVIDEND_PRICE_MULTIPLES = [1, 2].freeze

        BANKRUPTCY_ENDS_GAME_AFTER = :all_but_one

        BANK_CASH = 6_000

        CURRENCY_FORMAT_STR = 'K%s'

        STARTING_CASH = { 2 => 900, 3 => 600, 4 => 450 }.freeze

        CAPITALIZATION = :incremental

        MUST_SELL_IN_BLOCKS = true

        SELL_AFTER = :operate

        SELL_BUY_ORDER = :sell_buy

        HOME_TOKEN_TIMING = :float

        MUST_BUY_TRAIN = :always

        CERT_LIMIT = { 2 => 18, 3 => 12, 4 => 9 }.freeze

        EBUY_DEPOT_TRAIN_MUST_BE_CHEAPEST = false

        ASSIGNMENT_TOKENS = {
          'Mine' => '/icons/18_scan/mine_token.svg',
          'Ferry' => '/icons/18_scan/ferry_token.svg',
        }.freeze

        PLAYER_VALUE_INCLUDES_COMPANIES = false
        DESTINATION_BONUS = 80
        MINE_HEX = 'A20'
        COPENHAGEN = 'F3'

        SJ_START_PRICE = 100

        MINOR_SUBSIDY = 10

        TOKEN_PRICES = {
          'Mine' => 50,
          'Ferry' => 20,
        }.freeze

        FERRY_HEX = 'G12'

        EVENTS_TEXT = Base::EVENTS_TEXT.merge(
          'float_3' => [
            '30% to float',
            'An unstarted corporation needs 30% sold to start for the first time',
          ],
          'float_4' => [
            '40% to float',
            'An unstarted corporation needs 40% sold to start for the first time',
          ],
          'float_5' => [
            '50% to float',
            'An unstarted corporation needs 50% sold to start for the first time',
          ],
          'close_minors' => [
            'SJ merger',
            'Minors are closed, transferring all assets to SJ. Minor owners get a 10% SJ share',
          ],
          'full_cap' => [
            'Full Capitalization',
            'All unfloated corporations will receive full funding on float',
          ],
        ).freeze

        STATUS_TEXT = {
          'sj_can_float' => [
            'SJ can float',
            'SJ can float if 50% of its shares are sold, receiving K700 from the bank',
          ],
        }.freeze

        MARKET = [
          %w[82 90 100 110 122 135 150 165 180 200 220 245 270 300 330 360 400],
          %w[75 82 90 100 110 122 135 150 165 180 200 220 245 270],
          %w[70 75 82 90 100p 110 122 135 150 165 180],
          %w[65 70 75 82p 90p 100 110 122],
          %w[60 65 70p 75p 82 90],
          %w[50 60 65 70 75],
          %w[40 50 60 65],
        ].freeze

        PHASES = [
          {
            name: '2',
            train_limit: { minor: 2, major: 4 },
            tiles: [:yellow],
            operating_rounds: 2,
          },
          {
            name: '3',
            on: '3',
            train_limit: { minor: 2, major: 4 },
            tiles: %i[yellow green],
            operating_rounds: 2,
          },
          {
            name: '4',
            on: '4',
            train_limit: { minor: 1, major: 3 },
            tiles: %i[yellow green],
            operating_rounds: 2,
          },
          {
            name: '5',
            on: '5',
            train_limit: { national: 3, major: 2 },
            tiles: %i[yellow green brown],
            operating_rounds: 2,
            status: %w[sj_can_float],
          },
          {
            name: '5E',
            on: '5E',
            train_limit: { national: 3, major: 2 },
            tiles: %i[yellow green brown],
            operating_rounds: 2,
            status: %w[sj_can_float],
          },
          {
            name: '4D',
            on: '4D',
            train_limit: { national: 3, major: 2 },
            tiles: %i[yellow green brown],
            operating_rounds: 2,
            status: %w[sj_can_float],
          },
        ].freeze

        TRAINS = [
          {
            name: '2',
            distance: 2,
            price: 100,
            rusts_on: '4',
            num: 6,
            variants: [
              {
                name: '1+1',
                distance: [
                  { 'nodes' => ['town'], 'pay' => 1, 'visit' => 1 },
                  { 'nodes' => %w[city town], 'pay' => 1, 'visit' => 1 },
                ],
                price: 80,
              },
            ],
          },
          {
            name: '3',
            distance: 3,
            price: 200,
            rusts_on: '5',
            num: 4,
            variants: [
              {
                name: '2+2',
                distance: [
                  { 'nodes' => ['town'], 'pay' => 2, 'visit' => 2 },
                  { 'nodes' => %w[city town], 'pay' => 2, 'visit' => 2 },
                ],
                price: 180,
              },
            ],
            events: [
              { 'type' => 'float_3' },
            ],
          },
          {
            name: '4',
            distance: 4,
            price: 300,
            rusts_on: '4D',
            num: 3,
            variants: [
              {
                name: '3+3',
                distance: [
                  { 'nodes' => ['town'], 'pay' => 3, 'visit' => 3 },
                  { 'nodes' => %w[city town], 'pay' => 3, 'visit' => 3 },
                ],
                price: 280,
              },
            ],
            events: [
              { 'type' => 'float_4' },
            ],
          },
          {
            name: '5',
            distance: 5,
            price: 500,
            num: 2,
            variants: [
              {
                name: '4+4',
                distance: [
                  { 'nodes' => ['town'], 'pay' => 4, 'visit' => 4 },
                  { 'nodes' => %w[city town], 'pay' => 4, 'visit' => 4 },
                ],
                price: 480,
              },
            ],
            events: [
              { 'type' => 'float_5' },
              { 'type' => 'close_companies' },
              { 'type' => 'full_cap' },
              { 'type' => 'close_minors' },
            ],
          },
          {
            name: '5E',
            distance: [
              { 'nodes' => ['city'], 'pay' => 5, 'visit' => 5 },
              { 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 },
            ],
            available_on: '5',
            price: 600,
            num: 2,
          },
          {
            name: '4D',
            distance: [
              { 'nodes' => ['city'], 'pay' => 4, 'visit' => 4, 'multiplier' => 2 },
              { 'nodes' => ['town'], 'pay' => 0, 'visit' => 99 },
            ],
            available_on: '5E',
            price: 800,
            num: 6,
          },
        ].freeze

        def setup
          par_corporation(sj, @stock_market.par_prices.find { |price| price.price == SJ_START_PRICE })
          @exchange_shares = sj.shares.last(@minors.size)
          @exchange_shares.each { |share| share.buyable = false }
          @minors.each do |minor|
            hex_by_id(minor.coordinates).tile.cities[minor.city || 0].add_reservation!(minor)
            destination(minor).assign!(minor)
          end
          @private_shares = {}
          all_companies_with_ability(:shares) do |company, ability|
            share = ability.shares.first
            @private_shares[company] = share
            share.buyable = false
          end
        end

        def destination(minor)
          hex_by_id(minor.destination_coordinates)
        end

        def next_round!
          return super if !@round.auction? || buyable_bank_owned_companies.empty?

          @operating_rounds = @phase.operating_rounds
          reorder_players
          @round = new_operating_round
        end

        def corporation_opts
          two_player? && @optional_rules&.include?(:two_player_share_limit) ? { max_ownership_percent: 70 } : {}
        end

        def all_corporations
          minors + corporations
        end

        def new_auction_round
          Round::Auction.new(self, [
            G18Scan::Step::CompanyPendingPar,
            G18Scan::Step::BuyCert,
          ])
        end

        def stock_round
          Round::Stock.new(self, [
            Engine::Step::DiscardTrain,
            G18Scan::Step::CompanyPendingPar,
            G18Scan::Step::BuySellParShares,
          ])
        end

        def init_share_pool
          SharePool.new(self, allow_president_sale: true, no_rebundle_president_buy: true)
        end

        def par_corporation(corporation, share_price)
          super if corporation != sj || !sj.share_price
        end

        def can_par?(corporation, parrer)
          return false if !corporation.ipoed && !corporation.par_pending && !corporation.presidents_share.buyable

          super
        end

        def can_buy_presidents_share_directly_from_market?(corporation)
          corporation.receivership?
        end

        def operating_order
          super.select(&:owned_by_player?)
        end

        def check_sale_timing?(entity, bundle)
          !bundle.corporation.receivership? && super
        end

        def bankrupt!(player, corporation)
          player.shares_by_corporation.each_value do |shares|
            next if shares.empty?

            @share_pool.transfer_shares(ShareBundle.new(shares.dup), @share_pool)
          end
          player.companies.each do |company|
            company.owner = @bank
            minor_by_id(company.id)&.owner = nil
          end
          player.companies.clear
          player.spend(player.cash, corporation) if player.cash.positive?
          declare_bankrupt(player)
        end

        def operating_round(round_num)
          Round::Operating.new(self, [
            G18Scan::Step::Bankrupt,
            G18Scan::Step::Track,
            G18Scan::Step::DestinationRun,
            G18Scan::Step::BonusToken,
            Engine::Step::Token,
            Engine::Step::Route,
            G18Scan::Step::Dividend,
            Engine::Step::DiscardTrain,
            G18Scan::Step::BuyTrain,
          ], round_num: round_num)
        end

        def assignment_tokens(assignment, simple_logos = false)
          return "/icons/#{assignment.logo_filename}" if assignment.is_a?(Engine::Minor)

          super
        end

        def must_buy_train?(entity)
          entity.corporation? && super
        end

        def ipo_name(_entity = nil)
          'Treasury'
        end

        def sj
          @sj ||= corporation_by_id('SJ')
        end

        def bonus_token_available?(id)
          company = company_by_id(id)
          return false if !company.owned_by_player? && !sj.floatable

          all_corporations.count { |entity| !entity.closed? && entity.assigned?(id) } < (id == 'Mine' ? 1 : 2)
        end

        def buy_bonus_token!(entity, id)
          company = company_by_id(id)
          price = TOKEN_PRICES.fetch(id)
          seller = company.owner || @bank
          entity.spend(price, seller)
          entity.assign!(id)
          @log << "#{entity.name} buys a #{id} token from #{seller.name} for #{format_currency(price)}"
          company.close! unless bonus_token_available?(id)
        end

        def check_destinations!(operator)
          index = @minors.index(operator) || 0
          @round.destinations = @minors.rotate(index).select do |minor|
            next if !minor.owned_by_player? || !destination(minor).assigned?(minor)

            nodes = @graph.connected_nodes_by_token(minor, minor.tokens.first.city)
            nodes[destination(minor).tile.cities.first]
          end
          @round.steps.find { |step| step.is_a?(G18Scan::Step::DestinationRun) }.start_runs
        end

        def destination_token_available?(minor)
          tile = destination(minor).tile
          minor.next_token && (tile.color == :yellow || tile.cities.first.tokenable?(minor, free: true))
        end

        def place_destination_token!(minor)
          city = destination(minor).tile.cities.first
          city.place_token(minor, minor.next_token, free: true, cheater: city.tile.color == :yellow)
          clear_graph
          @log << "#{minor.name} places a free station in #{city.hex.location_name}"
        end

        def consenter_for_choice(entity, choice, _label)
          owner = company_by_id(choice)&.owner
          owner if owner&.player? && owner != entity.player
        end

        def mine_included?(route)
          route.corporation.assigned?('Mine') && !express?(route.train) && route.hexes.any? { |h| h.id == MINE_HEX }
        end

        def mine_bonus?(route)
          mine_included?(route) && route == route.routes.find { |r| mine_included?(r) }
        end

        def ferry_bonus?(route)
          route.corporation.assigned?('Ferry') && route.all_hexes.any? { |hex| hex.id == FERRY_HEX }
        end

        def express?(train)
          %w[5E 4D].include?(train.name)
        end

        def after_buy_company(player, company, price)
          share = abilities(company, :shares)&.shares&.first
          share.buyable = true if share
          super
          place_home_token(share.corporation) if share&.corporation&.floated?

          return unless (minor = minor_by_id(company.sym))

          minor.owner = player
          return if minor.floated?

          @log << "Minor #{minor.name} floats"
          minor.float!
          place_home_token(minor)
          bank.spend(price, minor)
        end

        def after_par(corporation)
          super
          return unless corporation.capitalization == :incremental

          @private_shares.each do |company, share|
            next if !company.closed? || share.corporation != corporation || share.owner == corporation

            @bank.spend(corporation.par_price.price, corporation)
          end
        end

        def place_home_token(corporation)
          super unless corporation == sj
        end

        def float_str(entity)
          return 'Floats in phase 5' if entity == sj && !entity.floatable

          super
        end

        def float_corporation(corporation)
          if corporation == sj
            @bank.spend(SJ_START_PRICE * 7, sj)
            @log << "#{sj.name} floats and receives #{format_currency(SJ_START_PRICE * 7)}"
          else
            super
          end
          return unless corporation.capitalization == :full

          corporation.shares.dup.each do |share|
            @share_pool.transfer_shares(share.to_bundle, @share_pool, allow_president_change: false)
          end
        end

        def revenue_for(route, stops)
          revenue = super

          revenue += route.train.name == '4D' ? 40 : 20 if ferry_bonus?(route)
          revenue += 50 if mine_bonus?(route)

          revenue
        end

        def revenue_str(route)
          str = super

          str += ' + Stockholm-Åbo Ferry' if ferry_bonus?(route)
          str += ' + Lapland Ore Mine' if mine_bonus?(route)

          str
        end

        def check_distance(route, visits, train = nil)
          super
          if express?(train || route.train) && visits.count(&:city?) < 2
            raise GameError, 'Express trains must visit at least two cities'
          end

          offboards = visits.select { |node| node.city? && node.tile.color == :red }
          return if offboards.empty?

          raise GameError, 'Only one off-map area per route' if offboards.size > 1
          raise GameError, 'Off-map area must be a route end' unless [visits.first, visits.last].include?(offboards.first)
          raise GameError, 'Off-map area needs a station' unless offboards.first.tokened_by?(route.corporation)
        end

        def upgrades_to?(from, to, _special = false, selected_company: nil)
          return to.name == '403' if from.color == :white && from.label.to_s == 'COP'
          return to.name == '121' if from.name == '403'
          return to.name == '584' if from.name == '121'

          return to.name == (from.hex.id == 'D7' ? '623' : '582') if from.name == '622' && from.hex

          super
        end

        def update_float_percent(percent)
          @corporations.each do |corporation|
            next if corporation.floated? || corporation == sj

            corporation.float_percent = percent
          end

          @log << "-- Event: New corporations need #{percent}% shares sold to float --"
        end

        def event_float_3!
          update_float_percent(30)
        end

        def event_float_4!
          update_float_percent(40)
        end

        def event_float_5!
          update_float_percent(50)
        end

        def event_full_cap!
          @corporations.each do |corp|
            next if corp.floated?

            corp.capitalization = :full
            corp.spend(corp.cash, bank) if corp.cash.positive?
          end

          @log << '-- Event: New corporations will be started as full capitalization --'
        end

        def event_close_companies!
          @private_shares.each_value { |share| share.buyable = true }
          super
        end

        def event_close_minors!
          @minors.each_with_index do |minor, index|
            share = @exchange_shares[index]
            share.buyable = true
            destination(minor).remove_assignment!(minor)
            unless minor.floated?
              hex_by_id(minor.coordinates).tile.cities.each { |city| city.remove_reservation!(minor) }
              minor.close!
              next
            end

            @share_pool.buy_shares(minor.player, share, exchange: :free, allow_president_change: sj.ipoed) if minor.player
            merge_minor!(minor)
          end
          clear_graph
          sj.floatable = true
          float_corporation(sj) if sj.ipoed && sj.floated?
          @log << "-- Event: #{sj.name} is formed --"
        end

        def merge_minor!(minor)
          @log << "#{minor.name} transfers its assets to #{sj.name}"
          minor.tokens.select(&:used).each do |token|
            city = token.city
            token.remove!
            next if city.tokened_by?(sj)

            city.place_token(sj, sj.next_token, free: true, cheater: true, same_hex_allowed: true)
          end
          minor.assignments.each_key { |id| sj.assign!(id) }
          minor.spend(minor.cash, sj) if minor.cash.positive?
          minor.trains.dup.each { |train| buy_train(sj, train, :free) }
          minor.close!
        end
      end
    end
  end
end
