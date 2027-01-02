# frozen_string_literal: true

require_relative '../../../step/base'

module Engine
  module Game
    module G18Scan
      module Step
        class BuyCert < Engine::Step::Base
          attr_reader :companies

          def setup
            @companies = @game.companies.sort
            @bidders = entities.dup
          end

          def description
            auctioning ? 'Bid for the right to buy' : 'Buy a private or minor company'
          end

          def actions(entity)
            return [] if @companies.empty? || entity != current_entity
            return ['bid'] unless auctioning
            return ['pass'] if min_player_bid > max_player_bid(entity)

            %w[bid pass]
          end

          def active_entities
            [@bidders.first || @winner]
          end

          def auctioning
            :turn unless @bidders.empty?
          end

          def available
            @companies.select { |company| company.value <= current_entity.cash }
          end

          def visible?
            true
          end

          def players_visible?
            true
          end

          def bids
            {}
          end

          def may_purchase?(_company)
            !auctioning
          end

          def min_bid(company)
            company.value
          end

          def min_increment
            5
          end

          def min_player_bid
            @bid ? @bid + min_increment : 0
          end

          def max_player_bid(entity)
            entity.cash - @companies.first.value
          end

          def committed_cash(player, _show_hidden = false)
            player == @winner && @bid ? @bid + @companies.first.value : 0
          end

          def process_bid(action)
            return buy_company(action) unless auctioning

            price = action.price
            affordable = price.between?(min_player_bid, max_player_bid(action.entity))
            if action.company || !affordable || (price % min_increment).positive?
              raise GameError, 'Bid must be affordable and in increments of K5'
            end

            @bid = price
            @winner = action.entity
            @log << "#{@winner.name} bids #{@game.format_currency(price)}"
            @bidders.rotate!
            @priority = @bidders.first
            resolve_auction
          end

          def process_pass(action)
            log_pass(action.entity)
            @priority ||= action.entity
            @bidders.shift
            resolve_auction
          end

          private

          def resolve_auction
            return if !@bidders.empty? && @bidders.first != @winner

            @round.goto_entity!(@priority)
            if @winner
              @winner.spend(@bid, @game.bank) if @bid.positive?
            elsif @companies.size == @game.companies.size
              @winner = @priority
              @forced = true
            else
              return end_auction
            end

            @log << "#{@winner.name} wins the right to buy for #{@game.format_currency(@bid || 0)}"
            @bidders.clear
            @bid = nil
          end

          def buy_company(action)
            company = action.company
            if !available.include?(company) || action.price != company.value
              raise GameError, 'Choose an affordable company at face value'
            end

            @winner.spend(company.value, @game.bank)
            company.owner = @winner
            @winner.companies << company
            @companies.delete(company)
            @log << "#{@winner.name} buys #{company.name} for #{@game.format_currency(company.value)}"
            @game.after_buy_company(@winner, company, company.value)
            return end_auction if @forced

            @priority = @winner = nil
            @bidders = entities.rotate(entity_index)
          end

          def end_auction
            @companies.each { |company| company.owner = @game.bank }
            @companies.clear
            @log << 'Unsold companies remain in the Pool'
          end
        end
      end
    end
  end
end
