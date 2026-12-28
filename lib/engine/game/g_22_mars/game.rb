# frozen_string_literal: true

require_relative '../base'
require_relative 'meta'
require_relative 'entities'
require_relative 'map'
require_relative 'board'
require_relative 'cards'
require_relative 'finance'

module Engine
  module Game
    module G22Mars
      class Game < Game::Base
        include_meta(G22Mars::Meta)
        include Entities
        include Map
        include Board
        include Cards
        include Finance

        BANKRUPTCY_ENDS_GAME_AFTER = :all_but_one
        GAME_END_CHECK = { bankrupt: :immediate, stock_market: :current_or, fixed_round: :current_or }.freeze

        TRACK_RESTRICTION = :permissive

        BANK_CASH = :unlimited
        CURRENCY_FORMAT_STR = '%sc'

        STARTING_CASH = { 2 => 350, 3 => 260, 4 => 225 }.freeze

        CERT_LIMIT = 40
        PLAYER_VALUE_INCLUDES_COMPANIES = false

        CERT_LIMIT_INCLUDES_PRIVATES = false

        STOCKMARKET_COLORS = {
          par: :gray,
          multiple_buy: :red,
          endgame: :green,
        }.freeze

        CLOSED_CORP_TOKENS_REMOVED = false

        CAPITALIZATION = :incremental

        SELL_AFTER = :any_time
        SELL_BUY_ORDER = :sell_buy
        HOME_TOKEN_TIMING = :float

        CLOSED_CORP_RESERVATIONS_REMOVED = false

        MARKET_SHARE_LIMIT = 80

        COMPANY_CLASS = G22Mars::Company

        MARKET_TEXT = Base::MARKET_TEXT.merge(
          multiple_buy: 'Can buy two shares in the corporation per turn',
        )

        MARKET = [
          %w[90 100 110 120 130 145 160 175 195 215 235 255 275 300e],
          %w[80 90p 100 110 120 130 145 160 175 195 215 235 255],
          %w[70 80p 90 100 110 120 130 145 160 175 195 215],
          %w[60 70p 80 90 100 110 120 130 145 160 175],
          %w[50 60p 70 80 90 100 110 120 130 145],
          %w[45 50 55 65 75 85 95 105],
          %w[40 45 50 55 65 75],
          %w[35b 40b 45b 50b],
        ].freeze

        PHASES = [
          {
            name: '2',
            train_limit: 3,
            tiles: [:yellow],
            operating_rounds: 2,
          },
          {
            name: '3',
            on: '3',
            train_limit: 3,
            tiles: %i[yellow green],
            operating_rounds: 2,
          },
          {
            name: '4',
            on: '4',
            train_limit: 3,
            tiles: %i[yellow green],
            operating_rounds: 2,
          },
          {
            name: '5',
            on: '5',
            train_limit: 3,
            tiles: %i[yellow green brown],
            operating_rounds: 2,
          },
          {
            name: '7',
            on: '7',
            train_limit: 3,
            tiles: %i[yellow green brown gray],
            operating_rounds: 2,
          },
          {
            name: '8',
            on: '8',
            train_limit: 3,
            tiles: %i[yellow green brown gray black],
            operating_rounds: 2,
          },
        ].freeze

        TRAINS = [
          {
            name: '2',
            distance: 2,
            price: 110,
            rusts_on: '4',
            num: 6,
          },
          {
            name: '3',
            distance: 3,
            price: 180,
            rusts_on: '5',
            num: 4,
          },
          {
            name: '4',
            distance: 4,
            price: 280,
            rusts_on: '7',
            num: 3,
          },
          {
            name: '5',
            distance: 5,
            price: 400,
            rusts_on: '8',
            num: 3,
          },
          {
            name: '7',
            distance: 6,
            price: 520,
            num: 4,
          },
          {
            name: '8',
            distance: 6,
            price: 660,
            num: 5,
          },
          {
            name: '4R',
            distance: 4,
            price: 320,
            num: 3,
          },
        ].freeze

        # Game specific constants
        LAST_OR = 11
        REVOLT_ROUNDS = (5..8).freeze

        attr_reader :or

        def reduced?
          @players.size == 2 || (@players.size == 3 && @optional_rules.intersect?(%i[three_regions olympus_mons]))
        end

        def num_trains(train)
          return super - 1 if reduced? && %w[2 7 8].include?(train[:name])

          super
        end

        # Earlier hotseat saves can store a seed as a string.
        def initialize_seed(seed)
          super(seed.to_s.empty? ? nil : seed.to_i)
        end

        def setup_preround
          setup_cards
        end

        def setup
          setup_board
          @or = 0
          @revolt_round = self.class::REVOLT_ROUNDS.first + ((rand >> 12) % self.class::REVOLT_ROUNDS.size)
        end

        def init_round
          G22Mars::Round::PermitPurchase.new(self, [G22Mars::Step::SelectOrDiscard])
        end

        def operating_round(round_num)
          Engine::Round::Operating.new(self, [
            G22Mars::Step::ColonySlots,
            G22Mars::Step::AmusementPark,
            G22Mars::Step::SpecialChoose,
            [G22Mars::Step::UseCards, { blocked_only: true }],
            G22Mars::Step::Revolt,
            G22Mars::Step::TradeShares,
            G22Mars::Step::BuyTrain,
            G22Mars::Step::Track,
            G22Mars::Step::Route,
            G22Mars::Step::Dividend,
            G22Mars::Step::Token,
            G22Mars::Step::UseCards,
          ], round_num: round_num)
        end

        def new_operating_round(round_num = 1)
          @or += 1
          @operating_rounds = 1 if @or == self.class::LAST_OR
          check_revolt!
          super
        end

        def game_end_check_fixed_round?
          @or == self.class::LAST_OR
        end

        def game_ending_description
          reason, after = game_end_check
          return unless after

          cause = self.class::GAME_END_DESCRIPTION_REASON_MAP_TEXT[reason]
          return cause if @finished || after == :immediate

          final_or = @round.operating? ? @or : @or + 1
          [cause, "Game ends after OR #{final_or}"].compact.join(' - ')
        end

        def next_round!
          return end_game!(:fixed_round) if game_end_check_fixed_round?

          super
        end

        def revolt_happened?
          @revolt_happened
        end

        def check_revolt!
          return if revolt_happened? || !self.class::REVOLT_ROUNDS.cover?(@or)

          @game_timeline = nil
          if @or == @revolt_round
            @log << '-- Red cube! Convict colonies revolt. Revolt cards are now available. --'
            @revolt_happened = true
            revolt_colonies!
            revolt_cards!
          else
            @log << '-- Green cube. No revolt this round. --'
          end
        end

        def must_buy_train?(entity)
          return false unless entity.runnable_trains.empty?
          return true unless @depot.empty?

          # With no depot train left, another CEO may refuse to sell (§9.2).
          entity.cash.positive? && @depot.other_trains(entity).any? { |t| !t.operated && t.owner.owner == entity.owner }
        end

        def emergency_issuable_bundles(corporation)
          return [] unless must_buy_train?(corporation)

          needed = @depot.min_depot_price - corporation.cash
          return [] unless needed.positive?

          issuable_shares(corporation).select { |bundle| bundle.price - bundle.price_per_share < needed }
        end

        def emergency_issuable_cash(corporation)
          needed = @depot.min_depot_price - corporation.cash
          totals = [0]
          # Sell each issuer's shares together. The most expensive share can be last to cover the shortfall (§9.2).
          emergency_issuable_bundles(corporation).flat_map(&:shares).uniq.map(&:price).sort.each do |price|
            totals |= totals.filter_map { |total| total + price if total < needed }
          end
          totals.max
        end

        def can_go_bankrupt?(player, corporation, step = @round.active_step)
          return false unless must_buy_train?(corporation)
          return false if corporation.cash + player.cash >= @depot.min_depot_price
          return false unless issuable_shares(corporation).empty?

          !can_sell_any?(player, step)
        end

        def declare_bankrupt(player)
          @log << "#{player.name} goes bankrupt"
          player.companies.dup.each(&:close!)
          controlled = @corporations.select { |corp| corp.owner == player }
          transfer, close = controlled.partition { |corp| successor?(player, corp) }
          transfer.each { |corp| sell_shares_and_change_price(ShareBundle.new(player.shares_of(corp).dup)) }
          player.set_cash(0, @bank)
          super
          close.sort_by { |corp| corp == @round.current_entity ? 1 : 0 }.each { |corp| close_corporation(corp) }
        end

        def player_value(player)
          player.bankrupt ? 0 : super
        end

        def preprocess_action(action)
          return unless action.is_a?(Action::RunRoutes)

          routes = []
          action.routes.each do |route|
            connections = route.connection_hexes.map { |connection| restore_outpost(connection) }
            routes << Route.new(self, @phase, route.train, routes: routes, connection_hexes: connections)
          end
          routes.each_with_index do |route, index|
            submitted = route.connection_hexes
            raise GameError, 'Unknown route connection' if route.connection_data.empty?
            unless route.connection_data.each_cons(2).all? { |a, b| a[:right] == b[:left] }
              raise GameError, 'Disconnected route segments'
            end

            route.clear_cache!(all: true)
            next if route.connection_hexes == submitted

            history = action.entity.operating_history
            previous = history[history.keys.max]&.routes&.[](route.train)
            next if previous == submitted && action.routes[index].node_signatures == route.node_signatures

            raise GameError, 'Unknown route connection'
          end
          action.routes.replace(routes)
        end

        def restore_outpost(connection)
          raise GameError, 'Unknown route connection' if !connection.is_a?(Hash) || !connection['hexes'].is_a?(Array)

          from = @edge_stops[connection['from']]
          to = @edge_stops[connection['to']]
          return connection if !from && !to

          # The track may have been walked from either end of the segment.
          hexes = connection['hexes']
          if (from && !from.hex.neighbors.value?(hex_by_id(hexes.first))) ||
             (to && !to.hex.neighbors.value?(hex_by_id(hexes.last)))
            hexes = hexes.reverse
          end

          {
            'from' => from&.signature || connection['from'],
            'hexes' => [from&.hex&.id, *hexes, to&.hex&.id].compact,
            'to' => to&.signature || connection['to'],
          }
        end

        def check_other(route)
          return if @loading
          return if route.paths.all? { |path| mining_allowed?(route.corporation, path.hex) }

          raise GameError, 'A mining permit is required for this route'
        end

        def route_train_distance(route, train)
          return super unless hyperdrive?(train)
          return super unless route&.visited_stops&.any?(&:town?)

          train.distance + 1
        end

        def revenue_for(route, stops)
          stop_revenues(route, stops).sum
        end

        def stop_revenues(route, stops)
          values = stops.map { |stop| stop_revenue(route, stop) }
          return values if values.size < 2

          case route.train.name
          when '7'
            values[values.first >= values.last ? 0 : -1] *= 2
          when '8'
            values[0] *= 2
            values[-1] *= 2
          end
          values
        end

        def stop_revenue(route, stop)
          value = stop.route_revenue(@phase, route.train)
          if stop.city?
            return 0 if revolting?(stop)

            value = black_revenue(route.corporation, stop) if black_tile?(stop.tile)
            stop.tokens.compact.each do |token|
              next if token.type == :robot

              value += token.type == :convict ? 20 : 10
            end
          end
          value + card_bonus(route.corporation, stop)
        end

        def map_layer
          'G22Mars::Outposts'
        end

        def revenue_str(route)
          route.visited_stops.map { |stop| @edge_stops.key(stop) || stop.hex.name }.join('–')
        end

        def ipo_name(_entity = nil)
          'Treasury'
        end

        def timeline
          [
            'Draw a revolt cube before ORs 5–8 until the red cube is drawn.',
            'The game ends after OR 11 or the OR in which a share reaches 300c.',
          ]
        end

        def show_progress_bar?
          true
        end

        def game_timeline
          return @game_timeline if @game_timeline

          cells = [{ type: :PRE }]
          (1..self.class::LAST_OR).each do |number|
            cells << { type: :SR, label: "SR #{(number + 1) / 2}" } if number.odd?
            cells << { type: :OR, label: "OR #{number}", value: draw_revolt_marker(number) }
          end
          cells << { type: :End }
          @game_timeline = Timeline.new([cells], self.class::TIMELINE_TYPES, self)
        end

        def timeline_step
          @finished ? game_timeline.width - 1 : super
        end

        def draw_revolt_marker(number)
          return unless self.class::REVOLT_ROUNDS.include?(number)
          return '✔' if revolt_happened? && number == @revolt_round
          return '—' if revolt_happened? && number > @revolt_round
          return '✘' if number <= @or

          number == self.class::REVOLT_ROUNDS.last ? '✔' : '✘/✔'
        end

        def price_movement_chart
          [
            ['Action', 'Share Price Change'],
            ['Dividend 0 or withheld', '1 ←'],
            ['Dividend < 2x share price ', '1 →'],
            ['Dividend ≥ 2x share price', '2 →'],
            ['Each share sold', '1 ↓'],
            ['Fully owned at the end of SR', '1 ↑'],
          ]
        end

        def company_header(company)
          company.revolt? ? 'REVOLT!' : 'PERMIT'
        end

        def round_description(name, round_number = nil)
          return 'Permit Purchase Round' if name == 'PermitPurchase'
          return "Operating Round #{@or}" if name == self.class::OPERATING_ROUND_NAME

          super
        end
      end
    end
  end
end
